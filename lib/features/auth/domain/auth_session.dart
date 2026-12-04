/// The signed-in identity, as the app sees it.
///
/// Pure Dart: the domain layer imports only `package:mindspace/core/` and the
/// Dart SDK (AD-2). It never imports `package:supabase_flutter`.
library;

/// The person who is signed in.
class AuthUser {
  const AuthUser({required this.id, required this.email});

  /// The provider's user id — the same value `auth.uid()` returns, and the
  /// value the remote table's RLS policies key on (AD-16).
  final String id;

  /// The address the account was created with.
  final String email;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AuthUser && other.id == id && other.email == email;

  @override
  int get hashCode => Object.hash(id, email);

  @override
  String toString() => 'AuthUser($id)';
}

/// Whether a session exists.
enum AuthStatus {
  /// The app has not yet decided — the persisted session is still being read.
  unknown,

  /// No session. The sign-in gate is shown.
  signedOut,

  /// A session exists.
  signedIn,
}

/// A live session.
///
/// The access token is held in memory here and in secure storage on disk
/// (AD-19). It is never logged, never rendered and never written to a crash
/// report (AD-17).
class AuthSession {
  const AuthSession({
    required this.user,
    required this.accessToken,
    required this.expiresAt,
  });

  /// Who is signed in.
  final AuthUser user;

  /// The token a remote request carries.
  final String accessToken;

  /// When the access token stops being valid.
  final DateTime expiresAt;

  /// Whether the access token is past its expiry.
  ///
  /// The background drain uses this to decide whether it must refresh the
  /// session before it can make a remote call.
  bool isExpiredAt(DateTime now) => !now.isBefore(expiresAt);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AuthSession &&
          other.user == user &&
          other.accessToken == accessToken &&
          other.expiresAt == expiresAt;

  @override
  int get hashCode => Object.hash(user, accessToken, expiresAt);

  @override
  String toString() => 'AuthSession(${user.id})';
}
