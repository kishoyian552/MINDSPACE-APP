import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_secure_storage/test/test_flutter_secure_storage_platform.dart';
import 'package:flutter_secure_storage_platform_interface/flutter_secure_storage_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindspace/features/auth/data/secure_storage_local_storage.dart';

/// Installs the package's in-memory platform for the duration of a test.
void _useInMemoryStorage(Map<String, String> data) {
  FlutterSecureStoragePlatform.instance = TestFlutterSecureStoragePlatform(
    data,
  );
}

void main() {
  group('the secure-storage session store', () {
    test('persists a session under one namespaced key', () async {
      final data = <String, String>{};
      _useInMemoryStorage(data);
      final localStorage = SecureStorageLocalStorage(
        storage: const FlutterSecureStorage(),
      );

      await localStorage.persistSession('{"access_token":"abc"}');

      // The key is namespaced and deliberately not the package's default
      // `sb-<host>-auth-token`, so an accidental default cannot write a
      // second copy of the session into plain preferences (AD-19).
      expect(data.keys, <String>['mindspace.supabase.session']);
      expect(data['mindspace.supabase.session'], '{"access_token":"abc"}');
    });

    test('reads back the session it persisted', () async {
      _useInMemoryStorage(<String, String>{});
      final localStorage = SecureStorageLocalStorage(
        storage: const FlutterSecureStorage(),
      );

      await localStorage.persistSession('{"access_token":"abc"}');

      expect(await localStorage.accessToken(), '{"access_token":"abc"}');
    });

    test('reports that a session exists only once one is stored', () async {
      _useInMemoryStorage(<String, String>{});
      final localStorage = SecureStorageLocalStorage(
        storage: const FlutterSecureStorage(),
      );

      expect(await localStorage.hasAccessToken(), isFalse);

      await localStorage.persistSession('{"access_token":"abc"}');

      expect(await localStorage.hasAccessToken(), isTrue);
    });

    test('removes the persisted session', () async {
      final data = <String, String>{};
      _useInMemoryStorage(data);
      final localStorage = SecureStorageLocalStorage(
        storage: const FlutterSecureStorage(),
      );

      await localStorage.persistSession('{"access_token":"abc"}');
      await localStorage.removePersistedSession();

      expect(await localStorage.hasAccessToken(), isFalse);
      expect(await localStorage.accessToken(), isNull);
    });

    test('initializing against reachable storage succeeds', () async {
      _useInMemoryStorage(<String, String>{});
      final localStorage = SecureStorageLocalStorage(
        storage: const FlutterSecureStorage(),
      );

      await expectLater(localStorage.initialize(), completes);
    });
  });
}
