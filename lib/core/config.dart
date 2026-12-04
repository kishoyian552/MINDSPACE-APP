/// Compile-time configuration.
///
/// This is the only file in `lib/` that reads `String.fromEnvironment` (AD-15).
/// Every other module reads configuration through these typed getters.
///
/// No genuine secret is ever supplied here — the Supabase URL and anon key
/// are public identifiers, and the AI and speech provider keys live behind
/// the server-side proxy.
abstract final class AppConfig {
  /// The Supabase project URL, e.g. `https://abcdefg.supabase.co`.
  static const String supabaseUrl = String.fromEnvironment('SUPABASE_URL');

  /// The Supabase anon key. Public by design — Row Level Security is what
  /// protects the data (AD-16).
  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
  );

  /// The base URL of the server-side AI and speech proxy (AD-7).
  static const String proxyBaseUrl = String.fromEnvironment('PROXY_BASE_URL');

  /// Whether the cloud features have enough configuration to attempt a call.
  static bool get isCloudConfigured =>
      supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;

  /// Whether the proxy has a base URL to call.
  static bool get isProxyConfigured => proxyBaseUrl.isNotEmpty;
}
