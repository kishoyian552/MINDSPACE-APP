import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../core/errors/mindspace_exception.dart';
import '../../../core/logging/app_logger.dart';

/// Renews an expired session from its refresh token.
///
/// The background drain runs in a WorkManager isolate, where the in-memory
/// session does not exist (AD-10). The access token on disk expires, so a
/// drain that starts after the expiry would otherwise send a stale token and
/// leave its entries queued until the app was next opened. This class closes
/// that gap: it performs the provider's refresh-token grant, writes the new
/// session blob back to secure storage, and lets the drain proceed.
///
/// The grant is `POST {url}/token?grant_type=refresh_token` with the refresh
/// token in the body — the same call the provider's own client makes.
class SessionRefresher {
  const SessionRefresher({
    required this.baseUrl,
    required this.anonKey,
    required this.httpClient,
    this.timeout = const Duration(seconds: 15),
  });

  /// The provider's project URL.
  final String baseUrl;

  /// The provider's anon key. Public by design — the refresh token is the
  /// credential here, not this key.
  final String anonKey;

  /// The client the grant is made through.
  final http.Client httpClient;

  /// The per-request timeout.
  final Duration timeout;

  /// Renews the session in [blob] and returns the new session blob.
  ///
  /// The refreshed response carries the same keys the persisted blob uses —
  /// `access_token`, `refresh_token`, `expires_at` and `user` — so the
  /// response is persisted as-is and the two stay interchangeable.
  ///
  /// Throws [SessionExpiredException] when the refresh token is no longer
  /// accepted. The caller treats that as "there is no session", and the
  /// drain leaves its entries queued for the next sign-in.
  Future<String> refresh(String blob) async {
    final refreshToken = _refreshToken(blob);
    if (refreshToken == null) {
      throw const SessionExpiredException();
    }

    final uri = Uri.parse('$baseUrl/auth/v1/token')
        .replace(queryParameters: {'grant_type': 'refresh_token'});

    final http.Response response;
    try {
      response = await httpClient
          .post(
            uri,
            headers: <String, String>{
              'apikey': anonKey,
              'Content-Type': 'application/json',
            },
            body: jsonEncode(<String, String>{'refresh_token': refreshToken}),
          )
          .timeout(timeout);
    } on Exception {
      AppLogger.error('session.refresh.network');
      throw const NetworkException(endpoint: 'auth.refresh');
    }

    if (response.statusCode == 400 || response.statusCode == 401) {
      // The refresh token itself is no longer accepted. The session is gone
      // and only a fresh sign-in can restore it.
      AppLogger.error('session.refresh.rejected');
      throw const SessionExpiredException();
    }

    if (response.statusCode >= 400) {
      AppLogger.error('session.refresh.failed');
      throw ApiException(code: 'http_${response.statusCode}');
    }

    return response.body;
  }

  String? _refreshToken(String blob) {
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
    final token = json['refresh_token'];
    return token is String && token.isNotEmpty ? token : null;
  }
}
