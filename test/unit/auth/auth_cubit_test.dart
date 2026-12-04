import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mindspace/core/errors/mindspace_exception.dart';
import 'package:mindspace/features/auth/domain/auth_port.dart';
import 'package:mindspace/features/auth/domain/auth_session.dart';
import 'package:mindspace/features/auth/domain/auth_use_cases.dart';
import 'package:mindspace/features/auth/presentation/auth_cubit.dart';

/// A fake repository holding the session the test controls.
class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository();

  /// The session the repository reports.
  AuthSession? session;

  /// When set, every call raises this exception.
  Object? failure;

  /// The statuses the stream emits.
  final StreamController<AuthStatus> statuses =
      StreamController<AuthStatus>.broadcast();

  /// Whether the repository was asked to sign out.
  bool didSignOut = false;

  @override
  Future<AuthSession?> currentSession() async {
    final error = failure;
    if (error != null) {
      throw error;
    }
    return session;
  }

  @override
  Future<AuthSession> signUp({
    required String email,
    required String password,
  }) async {
    final error = failure;
    if (error != null) {
      throw error;
    }
    return session ??= _session();
  }

  @override
  Future<AuthSession> signIn({
    required String email,
    required String password,
  }) async {
    final error = failure;
    if (error != null) {
      throw error;
    }
    return session ??= _session();
  }

  @override
  Future<void> signOut() async {
    didSignOut = true;
    session = null;
  }

  @override
  Stream<AuthStatus> onStatusChanged() => statuses.stream;

  AuthSession _session() => AuthSession(
    user: const AuthUser(id: 'user-1', email: 'person@example.com'),
    accessToken: 'access-token',
    expiresAt: DateTime.utc(2026, 11, 30, 13),
  );
}

AuthSession _session() => AuthSession(
  user: const AuthUser(id: 'user-1', email: 'person@example.com'),
  accessToken: 'access-token',
  expiresAt: DateTime.utc(2026, 11, 30, 13),
);

void main() {
  group('the auth cubit', () {
    late FakeAuthRepository repository;

    setUp(() {
      repository = FakeAuthRepository();
    });

    tearDown(() {
      repository.statuses.close();
    });

    AuthCubit build({bool isCloudConfigured = true}) {
      return AuthCubit(
        signInUseCase: SignIn(repository),
        signUpUseCase: SignUp(repository),
        signOutUseCase: SignOut(repository),
        repository: repository,
        isCloudConfigured: isCloudConfigured,
      );
    }

    test('starts in the restoring state, not a false signed-out', () {
      final cubit = build();

      expect(cubit.state, isA<AuthRestoring>());

      cubit.close();
    });

    test('resolves to signed out when there is no session', () async {
      final cubit = build();

      await cubit.start();

      expect(cubit.state, isA<AuthSignedOut>());
      expect((cubit.state as AuthSignedOut).message, isNull);

      await cubit.close();
    });

    test('resolves to signed in when a session is persisted', () async {
      repository.session = _session();
      final cubit = build();

      await cubit.start();

      expect(cubit.state, isA<AuthSignedIn>());
      expect((cubit.state as AuthSignedIn).user.id, 'user-1');

      await cubit.close();
    });

    test(
      'reports that the cloud is unavailable when it is not configured',
      () async {
        final cubit = build(isCloudConfigured: false);

        await cubit.start();

        // The URL and the anon key come from `--dart-define` (AD-15). Without
        // them the app is device-only and says so.
        expect(cubit.state, isA<AuthUnavailable>());

        await cubit.close();
      },
    );

    test(
      'signing in with the right credentials reaches the signed-in state',
      () async {
        final cubit = build();
        await cubit.start();

        await cubit.signIn(email: 'person@example.com', password: 'secret');

        expect(cubit.state, isA<AuthSignedIn>());

        await cubit.close();
      },
    );

    test(
      'signing up with the right details reaches the signed-in state',
      () async {
        final cubit = build();
        await cubit.start();

        await cubit.signUp(email: 'person@example.com', password: 'secret');

        expect(cubit.state, isA<AuthSignedIn>());

        await cubit.close();
      },
    );

    test('wrong credentials explain themselves', () async {
      final cubit = build();
      await cubit.start();

      repository.failure = const AuthRequiredException();
      await cubit.signIn(email: 'person@example.com', password: 'wrong');

      expect(cubit.state, isA<AuthSignedOut>());
      expect(
        (cubit.state as AuthSignedOut).message,
        'That email and password do not match.',
      );

      await cubit.close();
    });

    test('an unconfirmed address is asked to confirm', () async {
      final cubit = build();
      await cubit.start();

      repository.failure = const AuthRequiredException();
      await cubit.signUp(email: 'person@example.com', password: 'secret');

      expect(
        (cubit.state as AuthSignedOut).message,
        'Confirm your email address, then sign in.',
      );

      await cubit.close();
    });

    test('a dead network says the notes are safe', () async {
      final cubit = build();
      await cubit.start();

      repository.failure = const NetworkException(endpoint: 'auth.signin');
      await cubit.signIn(email: 'person@example.com', password: 'secret');

      expect(cubit.state, isA<AuthFailure>());
      expect(
        (cubit.state as AuthFailure).message,
        'No connection. Your notes are safe on this device.',
      );

      await cubit.close();
    });

    test('a rate limit asks the person to wait', () async {
      final cubit = build();
      await cubit.start();

      repository.failure = const ApiException(code: 'rate_limited');
      await cubit.signIn(email: 'person@example.com', password: 'secret');

      expect(
        (cubit.state as AuthFailure).message,
        'Too many attempts. Try again shortly.',
      );

      await cubit.close();
    });

    test('an expired session signs out without touching the local notes', () async {
      final cubit = build();
      await cubit.start();

      repository.failure = const SessionExpiredException();
      await cubit.signIn(email: 'person@example.com', password: 'secret');

      // AD-18: an expired session redirects to sign-in, preserving local data.
      expect(cubit.state, isA<AuthSignedOut>());

      await cubit.close();
    });

    test('signing out clears the session', () async {
      final cubit = build();
      await cubit.start();
      await cubit.signIn(email: 'person@example.com', password: 'secret');

      await cubit.signOut();

      expect(cubit.state, isA<AuthSignedOut>());
      expect(repository.didSignOut, isTrue);

      await cubit.close();
    });

    test('the provider signing out ends the session', () async {
      final cubit = build();
      await cubit.start();
      await cubit.signIn(email: 'person@example.com', password: 'secret');

      repository.statuses.add(AuthStatus.signedOut);
      await Future<void>.delayed(Duration.zero);

      // The provider's own stream tells us the session died — an expired
      // refresh token, a revoked session.
      expect(cubit.state, isA<AuthSignedOut>());

      await cubit.close();
    });

    test(
      'clearing a message returns the screen to a plain signed-out',
      () async {
        final cubit = build();
        await cubit.start();

        repository.failure = const AuthRequiredException();
        await cubit.signIn(email: 'person@example.com', password: 'wrong');

        cubit.clearMessage();

        expect((cubit.state as AuthSignedOut).message, isNull);

        await cubit.close();
      },
    );
  });
}
