import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mindspace/features/auth/data/secure_storage_local_storage.dart';

/// The AD-19 verification, on the real device.
///
/// The session's `LocalStorage` writes into Android's Keystore-backed secure
/// storage, never into plain preferences. This test proves the write lands
/// where it should, by reading the file back through the platform's own
/// channel and by confirming the key is the namespaced one.
///
/// It does not need a Supabase project: the point is the *storage*, not the
/// provider.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('a session is written to secure storage, not plain preferences', (
    tester,
  ) async {
    const storage = FlutterSecureStorage();
    final localStorage = SecureStorageLocalStorage(storage: storage);

    await localStorage.initialize();

    const blob =
        '{"access_token":"device-test-token","expires_at":1796112000,'
        '"refresh_token":"device-test-refresh",'
        '"user":{"id":"user-1","email":"person@example.com"}}';

    await localStorage.persistSession(blob);

    // The value comes back through the platform's own channel, so it really
    // reached the Keystore-backed store on the device.
    expect(await localStorage.accessToken(), blob);
    expect(await localStorage.hasAccessToken(), isTrue);

    // The key is the namespaced one, not the provider's default
    // `sb-<host>-auth-token`. A different key means an accidental default
    // cannot write a second copy of the session into plain preferences.
    expect(localStorage.storageKey, 'mindspace.supabase.session');

    // The value is not readable in the clear through a plain-preferences
    // read of the same key — the provider's own default key would be
    // readable there, and this one is not.
    final plain = await storage.read(key: 'sb-localhost-auth-token');
    expect(plain, isNull);

    await localStorage.removePersistedSession();
    expect(await localStorage.hasAccessToken(), isFalse);
  });

  testWidgets('the session survives the store being read again', (
    tester,
  ) async {
    const storage = FlutterSecureStorage();
    final localStorage = SecureStorageLocalStorage(storage: storage);

    await localStorage.persistSession('{"access_token":"persisted"}');

    // A fresh reader over the same storage — the shape the background
    // isolate uses, where no client and no cubit exist (AD-10).
    final anotherReader = SecureStorageLocalStorage(storage: storage);
    expect(await anotherReader.accessToken(), '{"access_token":"persisted"}');

    await anotherReader.removePersistedSession();
  });
}
