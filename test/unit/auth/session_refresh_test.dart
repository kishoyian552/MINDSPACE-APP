import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mindspace/core/errors/mindspace_exception.dart';
import 'package:mindspace/features/auth/data/session_refresher.dart';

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

/// A client that always fails, standing in for a dead network.
class _UnreachableClient extends http.BaseClient {
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    throw const NetworkException(endpoint: 'auth.refresh');
  }
}

SessionRefresher _refresher(http.Client client) => SessionRefresher(
  baseUrl: 'https://project.supabase.co',
  anonKey: 'anon-key',
  httpClient: client,
);

void main() {
  group('the session refresh grant', () {
    test('asks the provider for a new session', () async {
      final client = _FakeHttpClient()
        ..body = '{"access_token":"renewed","refresh_token":"renewed-refresh"}';

      final renewed = await _refresher(client)
          .refresh('{"access_token":"old","refresh_token":"old-refresh"}');

      expect(renewed, contains('renewed'));
      expect(client.requests, hasLength(1));
      expect(client.requests.single.url.path, '/auth/v1/token');
      expect(client.requests.single.url.query, 'grant_type=refresh_token');
    });

    test('a rejected refresh token raises the expired-session error', () async {
      final client = _FakeHttpClient()..status = 400;

      // The refresh token itself is no longer accepted. The session is gone
      // and only a fresh sign-in can restore it (AD-18).
      await expectLater(
        _refresher(client).refresh('{"refresh_token":"stale"}'),
        throwsA(isA<SessionExpiredException>()),
      );
    });

    test('an unauthorized refresh raises the expired-session error', () async {
      final client = _FakeHttpClient()..status = 401;

      await expectLater(
        _refresher(client).refresh('{"refresh_token":"stale"}'),
        throwsA(isA<SessionExpiredException>()),
      );
    });

    test('a server failure raises the api error', () async {
      final client = _FakeHttpClient()..status = 500;

      await expectLater(
        _refresher(client).refresh('{"refresh_token":"token"}'),
        throwsA(isA<ApiException>().having((e) => e.code, 'code', 'http_500')),
      );
    });

    test('a dead network raises the network error', () async {
      await expectLater(
        _refresher(_UnreachableClient()).refresh('{"refresh_token":"token"}'),
        throwsA(isA<NetworkException>()),
      );
    });

    test(
      'a blob with no refresh token raises the expired-session error',
      () async {
        final client = _FakeHttpClient();

        await expectLater(
          _refresher(client).refresh('{"access_token":"old"}'),
          throwsA(isA<SessionExpiredException>()),
        );
        expect(client.requests, isEmpty);
      },
    );

    test(
      'a blob that is not valid json raises the expired-session error',
      () async {
        await expectLater(
          _refresher(_FakeHttpClient()).refresh('not json'),
          throwsA(isA<SessionExpiredException>()),
        );
      },
    );
  });
}
