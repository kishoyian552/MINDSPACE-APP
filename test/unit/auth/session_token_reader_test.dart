import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_secure_storage/test/test_flutter_secure_storage_platform.dart';
import 'package:flutter_secure_storage_platform_interface/flutter_secure_storage_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mindspace/core/errors/mindspace_exception.dart';
import 'package:mindspace/features/auth/data/auth_session_store.dart';
import 'package:mindspace/features/auth/data/secure_storage_local_storage.dart';
import 'package:mindspace/features/auth/data/session_refresher.dart';
import 'package:mindspace/features/auth/data/session_token_reader_impl.dart';

/// The moment the fixtures are written against.
final DateTime _now = DateTime.utc(2026, 11, 30, 12);

/// A session blob with an expiry [secondsFromNow] away.
String _blob({
  required int secondsFromNow,
  String accessToken = 'access-token',
}) {
  final expiresAt =
      _now.add(Duration(seconds: secondsFromNow)).millisecondsSinceEpoch ~/
      1000;
  return '{"access_token":"$accessToken","expires_at":$expiresAt,'
      '"refresh_token":"refresh-token","user":{"id":"user-1",'
      '"email":"person@example.com"}}';
}

/// A fake HTTP client that answers the refresh grant.
class _FakeHttpClient extends http.BaseClient {
  _FakeHttpClient();

  /// The status the next request answers with.
  int status = 200;

  /// The body the next request answers with.
  String body = '';

  /// The requests that were made.
  final List<http.BaseRequest> requests = [];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    requests.add(request);
    return http.StreamedResponse(
      Stream<List<int>>.value(body.codeUnits),
      status,
    );
  }
}

AuthSessionStore _storeOver(Map<String, String> data) {
  FlutterSecureStoragePlatform.instance = TestFlutterSecureStoragePlatform(
    data,
  );
  return AuthSessionStore(
    localStorage: SecureStorageLocalStorage(
      storage: const FlutterSecureStorage(),
    ),
  );
}

void main() {
  group('the session token reader', () {
    test('reads the token from storage with no client and no cubit', () async {
      // The background drain runs in a WorkManager isolate, where no Supabase
      // client and no cubit exist. The token must come from disk alone
      // (AD-10).
      final store = _storeOver(<String, String>{});
      await store.writeBlob(_blob(secondsFromNow: 3600));

      final reader = SecureSessionTokenReader(store: store, now: () => _now);

      expect(await reader.accessToken(), 'access-token');
      expect(await reader.isSignedIn(), isTrue);
    });

    test('reports no token when nothing is stored', () async {
      final store = _storeOver(<String, String>{});
      final reader = SecureSessionTokenReader(store: store, now: () => _now);

      expect(await reader.accessToken(), isNull);
      expect(await reader.isSignedIn(), isFalse);
    });

    test(
      'an expired session is renewed and the new blob is written back',
      () async {
        final data = <String, String>{};
        final store = _storeOver(data);
        await store.writeBlob(_blob(secondsFromNow: -60));

        final client = _FakeHttpClient()
          ..body =
              '{"access_token":"renewed-token","expires_at":1796112000,'
              '"refresh_token":"renewed-refresh","user":{"id":"user-1"}}';
        final reader = SecureSessionTokenReader(
          store: store,
          now: () => _now,
          refresher: SessionRefresher(
            baseUrl: 'https://project.supabase.co',
            anonKey: 'anon-key',
            httpClient: client,
          ),
        );

        expect(await reader.accessToken(), 'renewed-token');

        // The renewed blob replaces the expired one, so the next isolate reads
        // a live session.
        expect(data['mindspace.supabase.session'], contains('renewed-token'));
        expect(client.requests, hasLength(1));
        expect(client.requests.single.url.query, 'grant_type=refresh_token');
      },
    );

    test(
      'a rejected refresh reports no token rather than a stale one',
      () async {
        final store = _storeOver(<String, String>{});
        await store.writeBlob(_blob(secondsFromNow: -60));

        final client = _FakeHttpClient()..status = 400;
        final reader = SecureSessionTokenReader(
          store: store,
          now: () => _now,
          refresher: SessionRefresher(
            baseUrl: 'https://project.supabase.co',
            anonKey: 'anon-key',
            httpClient: client,
          ),
        );

        // The refresh token is no longer accepted. There is no session to
        // offer, and the drain's entries stay queued for the next sign-in.
        expect(await reader.accessToken(), isNull);
      },
    );

    test(
      'a network failure during the refresh keeps the stale token',
      () async {
        final store = _storeOver(<String, String>{});
        await store.writeBlob(_blob(secondsFromNow: -60));

        final reader = SecureSessionTokenReader(
          store: store,
          now: () => _now,
          refresher: SessionRefresher(
            baseUrl: 'https://project.supabase.co',
            anonKey: 'anon-key',
            httpClient: _UnreachableClient(),
          ),
        );

        // The network is down. The stale token is the best we have; the remote
        // call fails and the drain leaves its entry claimable.
        expect(await reader.accessToken(), 'access-token');
      },
    );

    test('an expired session with no refresher keeps its token', () async {
      final store = _storeOver(<String, String>{});
      await store.writeBlob(_blob(secondsFromNow: -60));

      final reader = SecureSessionTokenReader(store: store, now: () => _now);

      expect(await reader.accessToken(), 'access-token');
    });
  });
}

/// A client that always fails, standing in for a dead network.
class _UnreachableClient extends http.BaseClient {
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    throw const NetworkException(endpoint: 'auth.refresh');
  }
}
