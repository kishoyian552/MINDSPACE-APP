import '../../../core/errors/mindspace_exception.dart';
import '../../../core/logging/app_logger.dart';
import '../domain/auth_port.dart';
import '../../sync/domain/session_port.dart';
import 'auth_session_store.dart';
import 'session_refresher.dart';

/// The sync epic's [SessionTokenReader], satisfied by the auth epic.
///
/// The reader reads the persisted session **from disk**, never from the cubit
/// and never from an in-memory client. That is what makes it work in the
/// WorkManager background isolate, where neither exists (AD-10).
///
/// When the persisted access token has expired, the reader renews the session
/// through the refresh-token grant and writes the new blob back, so a
/// background drain does not stall behind an expired token.
class SecureSessionTokenReader implements SessionTokenReader {
  const SecureSessionTokenReader({
    required this.store,
    this.refresher,
    this.now = DateTime.now,
  });

  /// Where the persisted session lives.
  final AuthSessionStore store;

  /// Renews an expired session. Null when the cloud is not configured, in
  /// which case an expired token simply reports no session.
  final SessionRefresher? refresher;

  /// The clock, injectable so the expiry decision is testable.
  final DateTime Function() now;

  @override
  Future<String?> accessToken() async {
    final session = await store.read();
    if (session == null) {
      return null;
    }
    if (!session.isExpiredAt(now())) {
      return session.accessToken;
    }

    final grant = refresher;
    if (grant == null) {
      return session.accessToken;
    }

    final blob = await store.readBlob();
    if (blob == null) {
      return null;
    }

    try {
      final renewed = await grant.refresh(blob);
      await store.writeBlob(renewed);
      AppLogger.operation('session.refreshed');
      return _accessTokenOf(renewed);
    } on SessionExpiredException {
      // The refresh token is no longer accepted. There is no session to
      // offer, and the drain's entries stay queued for the next sign-in.
      AppLogger.error('session.expired');
      return null;
    } on NetworkException {
      // The network is down. The stale token is still the best we have; the
      // remote call will fail and the drain will leave its entry claimable.
      AppLogger.error('session.refresh.network');
      return session.accessToken;
    } on Exception {
      AppLogger.error('session.refresh.failed');
      return session.accessToken;
    }
  }

  @override
  Future<bool> isSignedIn() async => await store.read() != null;

  String? _accessTokenOf(String blob) {
    final session = store.parse(blob);
    return session?.accessToken;
  }
}

/// The auth epic's own read port, satisfied by the same store.
///
/// The sync epic has its own port — `SessionTokenReader` — because a port
/// belongs to the epic that consumes it. The two declare the same contract
/// from opposite sides, so the auth epic satisfies both.
class SecureAuthSessionReader implements AuthSessionReader {
  const SecureAuthSessionReader({required this.reader});

  /// The reader the sync epic's port is satisfied by.
  final SecureSessionTokenReader reader;

  @override
  Future<String?> accessToken() => reader.accessToken();

  @override
  Future<bool> isSignedIn() => reader.isSignedIn();
}
