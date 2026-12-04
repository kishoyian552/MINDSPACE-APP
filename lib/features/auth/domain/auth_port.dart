/// The auth epic's domain ports.
///
/// Pure Dart: the domain layer imports only `package:mindspace/core/` and the
/// Dart SDK (AD-2). It never imports `package:supabase_flutter`.
library;

import 'auth_session.dart';

/// What the auth epic can do.
///
/// The data layer implements this over the provider; the presentation layer
/// talks to use cases built on it and never to the provider directly (AD-2).
abstract interface class AuthRepository {
  /// The current session, or null when there is none.
  Future<AuthSession?> currentSession();

  /// Creates an account and signs in.
  ///
  /// Throws [AuthRequiredException] when the provider accepts the account but
  /// does not return a session — for instance while the address is still
  /// awaiting confirmation.
  Future<AuthSession> signUp({required String email, required String password});

  /// Signs in with an existing account.
  Future<AuthSession> signIn({required String email, required String password});

  /// Signs out and clears the persisted session.
  ///
  /// The local notes are untouched: signing out is not a delete (AD-18).
  Future<void> signOut();

  /// Emits whenever the session changes.
  Stream<AuthStatus> onStatusChanged();
}

/// The read side of the session, as the rest of the app sees it.
///
/// This is the auth epic's own read port. The sync epic has its own,
/// separate port — `SessionTokenReader` — because a port belongs to the
/// epic that consumes it. The auth epic satisfies both.
abstract interface class AuthSessionReader {
  /// The current access token, or null when there is no session.
  Future<String?> accessToken();

  /// Whether a session exists.
  Future<bool> isSignedIn();
}
