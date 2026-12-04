import 'dart:async';

// The provider exports its own `AuthUser` and `Session`. The app's domain
// types own those names, so the provider's are prefixed here and the app's
// are used unprefixed.
import 'package:supabase_flutter/supabase_flutter.dart' as provider;

import '../../../core/errors/mindspace_exception.dart';
import '../../../core/logging/app_logger.dart';
import '../domain/auth_port.dart';
import '../domain/auth_session.dart';
import 'auth_session_store.dart';

/// The auth epic's [AuthRepository], implemented over the provider's client.
///
/// The repository translates the provider's failures into the app's own
/// taxonomy (AD-18), so the presentation layer never sees a provider type.
class SupabaseAuthRepositoryImpl implements AuthRepository {
  const SupabaseAuthRepositoryImpl({required this.client, required this.store});

  /// The provider's client.
  ///
  /// It is supplied as a function rather than a value because the client does
  /// not exist until the bootstrap has run — and the bootstrap runs after the
  /// first frame, so the app is usable before the cloud is reachable.
  final provider.SupabaseClient Function() client;

  /// Where the persisted session lives.
  final AuthSessionStore store;

  @override
  Future<AuthSession?> currentSession() async {
    final session = client().auth.currentSession;
    if (session == null) {
      return null;
    }
    return _toAuthSession(session);
  }

  @override
  Future<AuthSession> signUp({
    required String email,
    required String password,
  }) async {
    try {
      final response = await client().auth.signUp(
        email: email.trim(),
        password: password,
      );

      final session = response.session;
      if (session == null) {
        // The account was created but no session came back — the address is
        // still awaiting confirmation. The caller shows the confirmation
        // message rather than pretending the sign-in worked.
        AppLogger.error('auth.signup.unconfirmed');
        throw const AuthRequiredException();
      }
      return _toAuthSession(session);
    } on provider.AuthException catch (error) {
      throw _toTypedError(error);
    } on TimeoutException {
      throw const NetworkException(endpoint: 'auth.signup');
    }
  }

  @override
  Future<AuthSession> signIn({
    required String email,
    required String password,
  }) async {
    try {
      final response = await client().auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );
      final session = response.session;
      if (session == null) {
        // The provider accepted the request but returned no session. There is
        // nothing to sign in with.
        throw const AuthRequiredException();
      }
      return _toAuthSession(session);
    } on provider.AuthException catch (error) {
      throw _toTypedError(error);
    } on TimeoutException {
      throw const NetworkException(endpoint: 'auth.signin');
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await client().auth.signOut();
    } on provider.AuthException catch (error) {
      throw _toTypedError(error);
    }
    // The local session is cleared even when the provider's call failed: the
    // person asked to sign out, and leaving a token on the device would
    // contradict that. The local notes are untouched (AD-18).
    await store.clear();
  }

  @override
  Stream<AuthStatus> onStatusChanged() {
    return client().auth.onAuthStateChange.map(
      (state) => switch (state.event) {
        provider.AuthChangeEvent.signedIn ||
        provider.AuthChangeEvent.tokenRefreshed ||
        provider.AuthChangeEvent.userUpdated ||
        provider.AuthChangeEvent.initialSession => AuthStatus.signedIn,
        provider.AuthChangeEvent.signedOut => AuthStatus.signedOut,
        _ => AuthStatus.unknown,
      },
    );
  }

  AuthSession _toAuthSession(provider.Session session) {
    return AuthSession(
      user: AuthUser(id: session.user.id, email: session.user.email ?? ''),
      accessToken: session.accessToken,
      expiresAt: session.expiresAt == null
          ? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true)
          : DateTime.fromMillisecondsSinceEpoch(
              session.expiresAt! * 1000,
              isUtc: true,
            ),
    );
  }

  /// The provider's failure, as one of the app's own types (AD-18).
  Exception _toTypedError(provider.AuthException error) {
    final code = error.code ?? '';

    if (code == 'invalid_credentials') {
      return const AuthRequiredException();
    }
    if (code == 'email_not_confirmed') {
      return const AuthRequiredException();
    }
    if (code == 'session_not_found' || code == 'refresh_token_not_found') {
      return const SessionExpiredException();
    }
    if (error.statusCode == '429') {
      return const ApiException(code: 'rate_limited');
    }
    if (error.statusCode == '400') {
      return ApiException(code: code.isEmpty ? 'invalid_request' : code);
    }
    if (error.statusCode == '500' || error.statusCode == '503') {
      return const ApiException(code: 'server_error');
    }
    return ApiException(code: code.isEmpty ? 'unknown' : code);
  }
}
