import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_secure_storage/test/test_flutter_secure_storage_platform.dart';
import 'package:flutter_secure_storage_platform_interface/flutter_secure_storage_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindspace/features/auth/data/auth_session_store.dart';
import 'package:mindspace/features/auth/data/secure_storage_local_storage.dart';

/// A session blob in the shape `supabase_flutter` persists:
/// `jsonEncode(session.toJson())`.
String _blob({
  String accessToken = 'access-token',
  String refreshToken = 'refresh-token',
  int expiresAt = 1796112000,
  String userId = 'user-1',
  String email = 'person@example.com',
}) {
  return '{"access_token":"$accessToken","expires_in":3600,'
      '"expires_at":$expiresAt,"refresh_token":"$refreshToken",'
      '"token_type":"bearer","provider_token":null,'
      '"provider_refresh_token":null,'
      '"user":{"id":"$userId","email":"$email"}}';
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
  group('the session store', () {
    test(
      'reads the token, the expiry and the identity from the blob',
      () async {
        final store = _storeOver(<String, String>{});
        await store.writeBlob(_blob());

        final session = await store.read();

        expect(session, isNotNull);
        expect(session!.accessToken, 'access-token');
        expect(session.user.id, 'user-1');
        expect(session.user.email, 'person@example.com');
        expect(
          session.expiresAt,
          DateTime.fromMillisecondsSinceEpoch(1796112000 * 1000, isUtc: true),
        );
      },
    );

    test('reports no session when nothing is stored', () async {
      final store = _storeOver(<String, String>{});

      expect(await store.read(), isNull);
    });

    test('reports no session when the blob is not valid json', () async {
      final store = _storeOver(<String, String>{});
      await store.writeBlob('not json at all');

      // A corrupt session must not wedge the app on a permanent failure.
      expect(await store.read(), isNull);
    });

    test('reports no session when the blob carries no access token', () async {
      final store = _storeOver(<String, String>{});
      await store.writeBlob('{"user":{"id":"user-1"}}');

      expect(await store.read(), isNull);
    });

    test('reports no session when the blob carries no user', () async {
      final store = _storeOver(<String, String>{});
      await store.writeBlob('{"access_token":"abc"}');

      expect(await store.read(), isNull);
    });

    test('a missing expiry is read as already expired', () async {
      final store = _storeOver(<String, String>{});
      await store.writeBlob('{"access_token":"abc","user":{"id":"u"}}');

      final session = await store.read();

      expect(session, isNotNull);
      expect(session!.isExpiredAt(DateTime.utc(2026, 11, 30)), isTrue);
    });

    test('clearing removes the persisted session', () async {
      final store = _storeOver(<String, String>{});
      await store.writeBlob(_blob());

      await store.clear();

      expect(await store.read(), isNull);
    });

    test('the raw blob is readable for the refresh grant', () async {
      final store = _storeOver(<String, String>{});
      await store.writeBlob(_blob());

      // The refresh grant needs the whole blob, because the provider's
      // response carries a new token, a new refresh token and a new expiry
      // that must be written back together.
      expect(await store.readBlob(), contains('refresh-token'));
    });
  });
}
