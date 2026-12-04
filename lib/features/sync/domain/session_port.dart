/// The sync epic's read port onto the authenticated session.
///
/// The session itself belongs to the auth epic and lives in secure storage
/// (AD-19). The sync epic asks this port for the access token it attaches to
/// a remote request and never holds the token itself.
abstract interface class SessionTokenReader {
  /// The current access token, or null when there is no session.
  Future<String?> accessToken();

  /// Whether a session exists at all.
  Future<bool> isSignedIn();
}

/// The implementation used before the cloud epic ships.
///
/// It reports no session, so every remote call raises `AuthRequiredException`
/// and the drain leaves its entries claimable. It is not a stub that fakes a
/// working sync — the drain genuinely cannot reach the cloud without the auth
/// epic (AD-22).
class NoSessionTokenReader implements SessionTokenReader {
  const NoSessionTokenReader();

  @override
  Future<String?> accessToken() async => null;

  @override
  Future<bool> isSignedIn() async => false;
}
