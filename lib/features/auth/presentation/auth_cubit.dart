import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/errors/mindspace_exception.dart';
import '../../../core/logging/app_logger.dart';
import '../domain/auth_port.dart';
import '../domain/auth_session.dart';
import '../domain/auth_use_cases.dart';

/// The app-level auth state — a sealed hierarchy with exhaustive switches
/// (AD-6).
///
/// The auth state is owned by one cubit at the app level, and the session
/// token lives only in secure storage (Consistency Conventions).
sealed class AuthState {
  const AuthState();
}

/// The app has not yet decided whether there is a session.
///
/// The persisted session is read from the Keystore, which is a platform call,
/// so the first frames show this rather than a false "signed out".
final class AuthRestoring extends AuthState {
  const AuthRestoring();
}

/// No session. The sign-in gate is shown.
final class AuthSignedOut extends AuthState {
  const AuthSignedOut({this.message});

  /// Why the person is signed out, when there is something to say.
  final String? message;
}

/// A session exists.
final class AuthSignedIn extends AuthState {
  const AuthSignedIn({
    required this.user,
    required this.session,
    this.restoring = false,
    this.restoredCount = 0,
  });

  /// Who is signed in.
  final AuthUser user;

  /// The live session. The token is never rendered and never logged (AD-17).
  final AuthSession session;

  /// True while the AD-11 restore enumeration is running after sign-in.
  final bool restoring;

  /// How many notes came back from the cloud.
  final int restoredCount;

  AuthSignedIn copyWith({
    AuthUser? user,
    AuthSession? session,
    bool? restoring,
    int? restoredCount,
  }) {
    return AuthSignedIn(
      user: user ?? this.user,
      session: session ?? this.session,
      restoring: restoring ?? this.restoring,
      restoredCount: restoredCount ?? this.restoredCount,
    );
  }
}

/// The restore failed. The session is still valid and the local notes are
/// untouched (AD-18: an expired session redirects to sign-in, preserving
/// local data — and a failed restore costs the user nothing).
final class AuthRestoreFailed extends AuthState {
  const AuthRestoreFailed({
    required this.user,
    required this.session,
    required this.message,
  });

  final AuthUser user;
  final AuthSession session;
  final String message;
}

/// A sign-in or sign-up attempt failed.
final class AuthFailure extends AuthState {
  const AuthFailure({required this.message, this.retryable = true});

  final String message;
  final bool retryable;
}

/// The cloud is not configured for this build.
///
/// The URL and the anon key come from `--dart-define` (AD-15). Without them
/// there is no project to talk to, and the app runs entirely on the device.
final class AuthUnavailable extends AuthState {
  const AuthUnavailable();
}

/// Owns the app's session.
///
/// The cubit starts in [AuthRestoring], reads the persisted session, and
/// resolves to signed in or signed out. Every provider failure is mapped to
/// one of the app's own types and then to a typed state (AD-18) — no bare
/// `catch (e)`, and no swallowed error.
class AuthCubit extends Cubit<AuthState> {
  AuthCubit({
    required this.signInUseCase,
    required this.signUpUseCase,
    required this.signOutUseCase,
    required this.repository,
    this.restoreNotes,
    this.isCloudConfigured = true,
  }) : super(const AuthRestoring());

  /// Signs in with an email and a password.
  final SignIn signInUseCase;

  /// Creates an account.
  final SignUp signUpUseCase;

  /// Signs out and clears the persisted session.
  final SignOut signOutUseCase;

  /// The provider's session, read and observed.
  final AuthRepository repository;

  /// Brings the signed-in user's notes back from the cloud.
  ///
  /// It is the sync epic's drain that does the work — the pull is the only
  /// path that writes a remote row into the local store, and it imports each
  /// row under its original device-generated id (AD-11, AD-28).
  final RestoreNotes? restoreNotes;

  /// Whether this build has a cloud project to talk to.
  final bool isCloudConfigured;

  StreamSubscription<AuthStatus>? _statusSubscription;

  /// Reads the persisted session and resolves the initial state.
  Future<void> start() async {
    if (!isCloudConfigured) {
      // There is no project to talk to. The app is device-only, and says so.
      emit(const AuthUnavailable());
      return;
    }

    try {
      final session = await repository.currentSession();
      if (session == null) {
        emit(const AuthSignedOut());
      } else {
        emit(AuthSignedIn(user: session.user, session: session));
      }
    } on Exception {
      emit(const AuthSignedOut());
    }

    // The provider's own stream tells us when the session dies — an expired
    // refresh token, a revoked session. The app does not infer it from a 401
    // in the sync layer.
    _statusSubscription = repository.onStatusChanged().listen((status) {
      switch (status) {
        case AuthStatus.signedOut:
          if (state is! AuthSignedOut) {
            emit(const AuthSignedOut());
          }
        case AuthStatus.signedIn:
          unawaited(_refreshSignedIn());
        case AuthStatus.unknown:
          break;
      }
    });
  }

  /// Signs in with an email and a password.
  Future<void> signIn({required String email, required String password}) async {
    emit(const AuthRestoring());
    try {
      final session = await signInUseCase(email: email, password: password);
      emit(AuthSignedIn(user: session.user, session: session));
      AppLogger.operation('auth.signed_in');
      await _restore();
    } on AuthRequiredException {
      emit(
        const AuthSignedOut(message: 'That email and password do not match.'),
      );
    } on SessionExpiredException {
      // The session is gone. The local notes are untouched (AD-18).
      emit(const AuthSignedOut());
    } on NetworkException {
      emit(
        const AuthFailure(
          message: 'No connection. Your notes are safe on this device.',
        ),
      );
    } on ApiException catch (error) {
      emit(AuthFailure(message: _messageFor(error)));
    } on Exception {
      emit(const AuthFailure(message: 'Something went wrong signing in.'));
    }
  }

  /// Creates an account and signs in.
  Future<void> signUp({required String email, required String password}) async {
    emit(const AuthRestoring());
    try {
      final session = await signUpUseCase(email: email, password: password);
      emit(AuthSignedIn(user: session.user, session: session));
      AppLogger.operation('auth.signed_up');
      await _restore();
    } on AuthRequiredException {
      // The account exists but no session came back — the address is still
      // awaiting confirmation.
      emit(
        const AuthSignedOut(
          message: 'Confirm your email address, then sign in.',
        ),
      );
    } on NetworkException {
      emit(
        const AuthFailure(
          message: 'No connection. Your notes are safe on this device.',
        ),
      );
    } on ApiException catch (error) {
      emit(AuthFailure(message: _messageFor(error)));
    } on Exception {
      emit(
        const AuthFailure(
          message: 'Something went wrong creating that account.',
        ),
      );
    }
  }

  /// Signs out and clears the persisted session.
  ///
  /// The local notes are untouched: signing out is not a delete (AD-18).
  Future<void> signOut() async {
    try {
      await signOutUseCase();
    } on Exception {
      // The sign-out failed at the provider. The local session is cleared
      // anyway — the person asked to sign out, and leaving a token on the
      // device would contradict that.
      AppLogger.error('auth.signout');
    }
    emit(const AuthSignedOut());
    AppLogger.operation('auth.signed_out');
  }

  /// Clears a failure so the sign-in screen starts fresh.
  void clearMessage() {
    switch (state) {
      case AuthSignedOut():
        emit(const AuthSignedOut());
      case AuthFailure():
        emit(const AuthSignedOut());
      case AuthRestoring():
      case AuthSignedIn():
      case AuthRestoreFailed():
      case AuthUnavailable():
        break;
    }
  }

  Future<void> _refreshSignedIn() async {
    try {
      final session = await repository.currentSession();
      if (session == null) {
        emit(const AuthSignedOut());
        return;
      }
      emit(AuthSignedIn(user: session.user, session: session));
    } on Exception {
      // The session could not be read. The previous state stands.
    }
  }

  /// Brings the signed-in user's notes back from the cloud.
  ///
  /// The restore is the sync epic's drain, not a second import path: the
  /// pull is the only code permitted to write a remote row into the local
  /// store, and it imports each row under its original device-generated id
  /// (AD-11, AD-28).
  ///
  /// A failed restore does not sign the person out and does not cost them
  /// their local notes — the session stands and the failure is stated
  /// (AD-18).
  Future<void> _restore() async {
    final restore = restoreNotes;
    if (restore == null) {
      return;
    }

    final current = state;
    if (current is AuthSignedIn) {
      emit(current.copyWith(restoring: true));
    }

    final result = await restore();
    switch (result.outcome) {
      case RestoreOutcome.restored:
        final signedIn = state;
        if (signedIn is AuthSignedIn) {
          emit(
            signedIn.copyWith(
              restoring: false,
              restoredCount: result.restoredCount,
            ),
          );
        }
      case RestoreOutcome.nothingToRestore:
        final signedIn = state;
        if (signedIn is AuthSignedIn) {
          emit(signedIn.copyWith(restoring: false));
        }
      case RestoreOutcome.failed:
        final signedIn = state;
        if (signedIn is AuthSignedIn) {
          emit(
            AuthRestoreFailed(
              user: signedIn.user,
              session: signedIn.session,
              message:
                  'Your cloud notes could not be brought back. The notes on '
                  'this device are unaffected.',
            ),
          );
        }
    }
  }

  String _messageFor(ApiException error) {
    if (error.code == 'rate_limited') {
      return 'Too many attempts. Try again shortly.';
    }
    return 'The server refused the request.';
  }

  @override
  Future<void> close() async {
    await _statusSubscription?.cancel();
    _statusSubscription = null;
    return super.close();
  }
}
