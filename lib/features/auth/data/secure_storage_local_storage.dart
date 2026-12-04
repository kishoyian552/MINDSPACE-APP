import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
// `supabase_flutter` transitively exports `storage_client`'s own
// `StorageException`. The app's canonical AD-18 type wins — the taxonomy
// declares exactly one type per failure kind and every epic imports it
// rather than declaring its own.
import 'package:supabase_flutter/supabase_flutter.dart' hide StorageException;

import '../../../core/errors/mindspace_exception.dart';

/// The session's `LocalStorage`, backed by Android Keystore-backed secure
/// storage (AD-19).
///
/// This class exists because `supabase_flutter` 2.18.3 installs
/// `SharedPreferencesLocalStorage` when no `LocalStorage` is supplied — the
/// session's access and refresh tokens would land in plain preferences. The
/// architecture spine's AD-19 makes the override an obligation, not a
/// preference, so the client is constructed with this class explicitly.
///
/// The key is namespaced and deliberately **not** the package's default
/// `sb-<host>-auth-token`, so an accidental default cannot write a second
/// copy of the session into plain preferences.
class SecureStorageLocalStorage implements LocalStorage {
  const SecureStorageLocalStorage({
    required this.storage,
    this.storageKey = defaultKey,
  });

  /// The key the persisted session lives under.
  static const String defaultKey = 'mindspace.supabase.session';

  /// The secure storage the session is written to.
  final FlutterSecureStorage storage;

  /// The key the persisted session lives under.
  final String storageKey;

  @override
  Future<void> initialize() async {
    // A read probe: it confirms the Keystore is reachable before the client
    // tries to persist anything, and it surfaces a platform failure as the
    // typed error the taxonomy declares (AD-18).
    try {
      await storage.read(key: storageKey);
    } on PlatformException {
      throw const StorageException(operation: 'secure_storage.initialize');
    }
  }

  @override
  Future<bool> hasAccessToken() async {
    try {
      return await storage.containsKey(key: storageKey);
    } on PlatformException {
      throw const StorageException(operation: 'secure_storage.has_token');
    }
  }

  @override
  Future<String?> accessToken() async {
    try {
      return await storage.read(key: storageKey);
    } on PlatformException {
      throw const StorageException(operation: 'secure_storage.read');
    }
  }

  @override
  Future<void> removePersistedSession() async {
    try {
      await storage.delete(key: storageKey);
    } on PlatformException {
      throw const StorageException(operation: 'secure_storage.remove');
    }
  }

  @override
  Future<void> persistSession(String persistSessionString) async {
    try {
      await storage.write(key: storageKey, value: persistSessionString);
    } on PlatformException {
      throw const StorageException(operation: 'secure_storage.persist');
    }
  }
}
