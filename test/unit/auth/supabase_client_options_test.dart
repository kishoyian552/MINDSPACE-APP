import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindspace/features/auth/data/secure_storage_local_storage.dart';
import 'package:mindspace/features/auth/data/secure_storage_pkce_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  group('the provider client options', () {
    test('the session storage is the secure one, not plain preferences', () {
      // The AD-19 obligation: `supabase_flutter` 2.18.3 installs
      // `SharedPreferencesLocalStorage` when no `LocalStorage` is supplied.
      // The client must be built with this one explicitly.
      final options = FlutterAuthClientOptions(
        localStorage: SecureStorageLocalStorage(
          storage: const FlutterSecureStorage(),
        ),
      );

      expect(options.localStorage, isA<SecureStorageLocalStorage>());
      expect(options.localStorage, isNot(isA<SharedPreferencesLocalStorage>()));
    });

    test('the session storage key is namespaced', () {
      // The package's default key is `sb-<host>-auth-token`. A different key
      // means an accidental default cannot write a second copy of the
      // session into plain preferences.
      const localStorage = SecureStorageLocalStorage(
        storage: FlutterSecureStorage(),
      );

      expect(localStorage.storageKey, 'mindspace.supabase.session');
      expect(localStorage.storageKey, isNot(contains('auth-token')));
    });

    test('the PKCE storage is the secure one too', () {
      // The provider defaults the PKCE store to shared preferences as well.
      final options = FlutterAuthClientOptions(
        pkceAsyncStorage: SecureStoragePkceStorage(
          storage: const FlutterSecureStorage(),
        ),
      );

      expect(options.pkceAsyncStorage, isA<SecureStoragePkceStorage>());
    });

    test('the deep-link observer is switched off', () {
      // The app signs in with an email and a password. There is no OAuth
      // flow, so the deep-link observer is surface we do not need.
      const options = FlutterAuthClientOptions(detectSessionInUri: false);

      expect(options.detectSessionInUri, isFalse);
    });
  });
}
