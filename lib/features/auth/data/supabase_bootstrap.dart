import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config.dart';
import '../../../core/logging/app_logger.dart';
import 'secure_storage_local_storage.dart';
import 'secure_storage_pkce_storage.dart';

/// Builds the provider's client.
///
/// The construction is **not** optional detail — it is where AD-19 is
/// satisfied. `supabase_flutter` 2.18.3 installs `SharedPreferencesLocalStorage`
/// when no `LocalStorage` is supplied, which would write the session's access
/// and refresh tokens to plain preferences. The client is therefore built with
/// an explicit `flutter_secure_storage`-backed one.
///
/// The initialization is fired **after** `runApp`, never before it: it reads
/// the Keystore through a platform channel, and awaiting a platform call
/// before the first frame leaves the native splash on screen while the app is
/// already running.
class SupabaseBootstrap {
  SupabaseBootstrap({required this.secureStorage});

  /// The secure storage the session and the PKCE verifier live in.
  final FlutterSecureStorage secureStorage;

  bool _initialized = false;
  Future<void>? _pending;

  /// Whether the cloud is configured at all.
  ///
  /// The URL and the anon key come from `--dart-define` (AD-15). Without them
  /// there is no project to talk to, and the app runs entirely on the device.
  bool get isConfigured => AppConfig.isCloudConfigured;

  /// Builds the client, once.
  ///
  /// Safe to call more than once: the second call returns the first call's
  /// future rather than initializing twice.
  Future<void> initialize() {
    if (!isConfigured) {
      AppLogger.operation('auth.cloud_not_configured');
      return Future<void>.value();
    }
    final pending = _pending;
    if (pending != null) {
      return pending;
    }

    final started = _initialize();
    _pending = started;
    _initialized = true;
    return started;
  }

  /// Whether the client has been built.
  bool get isInitialized => _initialized;

  Future<void> _initialize() async {
    try {
      await Supabase.initialize(
        url: AppConfig.supabaseUrl,
        // `publishableKey` rather than the deprecated `anonKey`: a deprecated
        // use is an analyzer info, and the analyzer runs with `--fatal-infos`.
        publishableKey: AppConfig.supabaseAnonKey,
        authOptions: FlutterAuthClientOptions(
          // The mandatory AD-19 override.
          localStorage: SecureStorageLocalStorage(storage: secureStorage),
          // A secure PKCE store, so no plain-preferences write is possible
          // even if the flow type changes later.
          pkceAsyncStorage: SecureStoragePkceStorage(storage: secureStorage),
          // The app signs in with an email and a password. There is no OAuth
          // deep link, so the deep-link observer is surface we do not need.
          detectSessionInUri: false,
        ),
      );
      AppLogger.operation('auth.client_ready');
    } on Exception {
      AppLogger.error('auth.client_init');
    }
  }
}
