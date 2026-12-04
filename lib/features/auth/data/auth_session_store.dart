import 'dart:convert';

import 'package:flutter/services.dart';

import '../../../core/errors/mindspace_exception.dart';
import '../domain/auth_session.dart';
import 'secure_storage_local_storage.dart';

/// The persisted session, read back out of secure storage.
///
/// The blob is the provider's own session JSON — `supabase_flutter` writes
/// `jsonEncode(session.toJson())` through the `LocalStorage` (AD-19). This
/// class reads that blob and pulls out the three things the app needs: the
/// access token, the expiry and the identity.
///
/// It reads **from disk**, never from memory. That is what makes it usable
/// from the WorkManager background isolate, where no Supabase client and no
/// cubit exist (AD-10).
class AuthSessionStore {
  const AuthSessionStore({required this.localStorage});

  /// The secure storage the session lives in.
  final SecureStorageLocalStorage localStorage;

  /// The persisted session, or null when there is none.
  ///
  /// A blob that cannot be parsed is treated as no session — a corrupt
  /// session must not wedge the app on a permanent failure.
  Future<AuthSession?> read() async {
    final blob = await _readBlob();
    if (blob == null) {
      return null;
    }
    return parse(blob);
  }

  /// The persisted session's raw JSON, or null when there is none.
  ///
  /// The refresh grant needs the whole blob, because the provider's refresh
  /// response carries a new access token, a new refresh token and a new
  /// expiry that must all be written back together.
  Future<String?> readBlob() => _readBlob();

  /// Writes a session blob back, replacing what was there.
  Future<void> writeBlob(String blob) => localStorage.persistSession(blob);

  /// Removes the persisted session.
  Future<void> clear() => localStorage.removePersistedSession();

  Future<String?> _readBlob() async {
    try {
      return await localStorage.accessToken();
    } on PlatformException {
      throw const StorageException(operation: 'session_store.read');
    }
  }

  /// Parses a session blob.
  ///
  /// A blob that cannot be parsed yields null — a corrupt session must not
  /// wedge the app on a permanent failure.
  AuthSession? parse(String blob) {
    late final Map<String, dynamic> json;
    try {
      final decoded = jsonDecode(blob);
      if (decoded is! Map<String, dynamic>) {
        return null;
      }
      json = decoded;
    } on FormatException {
      return null;
    }

    final accessToken = json['access_token'];
    if (accessToken is! String || accessToken.isEmpty) {
      return null;
    }

    final user = json['user'];
    final userId = user is Map<String, dynamic> ? user['id'] : null;
    if (userId is! String || userId.isEmpty) {
      return null;
    }
    final email = user is Map<String, dynamic> ? user['email'] : null;

    return AuthSession(
      user: AuthUser(id: userId, email: email is String ? email : ''),
      accessToken: accessToken,
      expiresAt: _expiresAt(json['expires_at']),
    );
  }

  /// The expiry, from the provider's Unix timestamp in seconds.
  ///
  /// A missing expiry is read as "already expired", because a session whose
  /// lifetime cannot be established must not be trusted by a remote call.
  DateTime _expiresAt(Object? raw) {
    if (raw is! int) {
      return DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
    }
    return DateTime.fromMillisecondsSinceEpoch(raw * 1000, isUtc: true);
  }
}
