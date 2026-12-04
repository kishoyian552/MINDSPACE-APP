import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
// `supabase_flutter` transitively exports `storage_client`'s own
// `StorageException`. The app's canonical AD-18 type wins (AD-18).
import 'package:supabase_flutter/supabase_flutter.dart' hide StorageException;

import '../../../core/errors/mindspace_exception.dart';

/// The PKCE code verifier's storage, backed by secure storage (AD-19).
///
/// The provider's client defaults this to `SharedPreferencesGotrueAsyncStorage`
/// — a plain-preferences write. The app signs in with an email and a password,
/// so the PKCE flow never runs and the default is never written to; but
/// supplying a secure implementation means no plain-preferences write is
/// possible even if the flow type changes later.
class SecureStoragePkceStorage implements GotrueAsyncStorage {
  const SecureStoragePkceStorage({
    required this.storage,
    this.keyPrefix = 'mindspace.pkce.',
  });

  /// The secure storage the verifier lives in.
  final FlutterSecureStorage storage;

  /// The prefix every verifier key carries.
  final String keyPrefix;

  @override
  Future<String?> getItem({required String key}) async {
    try {
      return await storage.read(key: '$keyPrefix$key');
    } on PlatformException {
      throw const StorageException(operation: 'pkce_storage.read');
    }
  }

  @override
  Future<void> setItem({required String key, required String value}) async {
    try {
      await storage.write(key: '$keyPrefix$key', value: value);
    } on PlatformException {
      throw const StorageException(operation: 'pkce_storage.write');
    }
  }

  @override
  Future<void> removeItem({required String key}) async {
    try {
      await storage.delete(key: '$keyPrefix$key');
    } on PlatformException {
      throw const StorageException(operation: 'pkce_storage.remove');
    }
  }
}
