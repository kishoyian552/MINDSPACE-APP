import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../core/errors/mindspace_exception.dart';
import '../../../core/logging/app_logger.dart';
import '../domain/outbox_entry.dart';
import '../domain/remote_note_gateway.dart';

/// The sync epic's implementation of the remote note mirror.
///
/// The remote table and its RLS policies belong to the cloud epic (AD-5,
/// AD-16). This client speaks the Supabase REST shape and never holds a
/// service-role key — the session's access token is attached by the injected
/// token provider, and RLS decides what the request may see (AD-16).
class RemoteNoteGatewayImpl implements RemoteNoteGateway {
  const RemoteNoteGatewayImpl({
    required this.baseUrl,
    required this.anonKey,
    required this.accessToken,
    required this.httpClient,
  });

  /// The Supabase project URL.
  final String baseUrl;

  /// The Supabase anon key. Public by design — RLS is the protection
  /// (AD-16).
  final String anonKey;

  /// Supplies the session's access token, or null when there is no session.
  final Future<String?> Function() accessToken;

  final http.Client httpClient;

  /// The per-request timeout. A drain that waits longer than this on a dead
  /// network holds the process-wide mutex for too long, so the ceiling is
  /// the standard fifteen seconds (AD-10).
  static const Duration _timeout = Duration(seconds: 15);

  @override
  Future<void> upsertNote({
    required String entryId,
    required String noteId,
    required Map<String, Object?> fields,
  }) async {
    final token = await accessToken();
    if (token == null) {
      throw const AuthRequiredException();
    }

    // The write is keyed on the entry id, so a retried drain cannot
    // duplicate its effect (AD-10). The note's own id is the device id,
    // sent verbatim — the server never mints a competing one (AD-11,
    // AD-30).
    final response = await _send(
      method: 'POST',
      path: '/rest/v1/notes',
      token: token,
      body: {'id': noteId, ..._toRemoteRow(fields), 'idempotency_key': entryId},
      prefer: 'resolution=merge-duplicates',
    );

    AppLogger.route('POST /rest/v1/notes', status: response.statusCode);
  }

  @override
  Future<void> deleteNote({
    required String entryId,
    required String noteId,
    required DateTime deletedAt,
  }) async {
    final token = await accessToken();
    if (token == null) {
      throw const AuthRequiredException();
    }

    final response = await _send(
      method: 'DELETE',
      path: '/rest/v1/notes',
      token: token,
      query: {'id': 'eq.$noteId'},
      body: {'deleted_at': deletedAt.toUtc().toIso8601String()},
      prefer: 'return=minimal',
    );

    AppLogger.route('DELETE /rest/v1/notes', status: response.statusCode);
  }

  @override
  Future<List<RemoteNote>> changedSince(DateTime? since) async {
    final token = await accessToken();
    if (token == null) {
      throw const AuthRequiredException();
    }

    final query = <String, String>{
      'select':
          'id,title,body,category_id,updated_at,is_favourite,is_pinned,'
          'is_archived,was_captured_by_voice,tags,deleted_at',
    };
    if (since != null) {
      query['updated_at'] = 'gt.${since.toUtc().toIso8601String()}';
    }

    final response = await _send(
      method: 'GET',
      path: '/rest/v1/notes',
      token: token,
      query: query,
    );

    AppLogger.route('GET /rest/v1/notes', status: response.statusCode);

    final decoded = jsonDecode(response.body) as List<dynamic>;
    return decoded
        .map((row) => row as Map<String, dynamic>)
        // A tombstoned row is a deleted note. It must never reach the
        // applier, or the pull would resurrect the note AD-27 forbids.
        .where((row) => row['deleted_at'] == null)
        .map(_toRemoteNote)
        .toList();
  }

  @override
  Future<List<String>> remoteNoteIds() async {
    final token = await accessToken();
    if (token == null) {
      throw const AuthRequiredException();
    }

    final response = await _send(
      method: 'GET',
      path: '/rest/v1/notes',
      token: token,
      // `deleted_at` is requested alongside the id so the tombstoned rows can
      // be filtered out. A deleted note is not a note the account holds.
      query: {'select': 'id,deleted_at'},
    );

    AppLogger.route('GET /rest/v1/notes', status: response.statusCode);

    final decoded = jsonDecode(response.body) as List<dynamic>;
    return decoded
        .map((row) => row as Map<String, dynamic>)
        .where((row) => row['deleted_at'] == null)
        .map((row) => row['id'] as String)
        .toList();
  }

  /// The outbox payload as a remote row.
  ///
  /// The payload is camelCase, because it is the local entity's shape. The
  /// remote table is snake_case, because that is what the read path and the
  /// migration already use. This mapper is where the two meet.
  ///
  /// `updatedAt` is deliberately dropped: the remote row's timestamp is
  /// stamped by the database server, and the device's own clock is never
  /// used for conflict detection (AD-9).
  Map<String, Object?> _toRemoteRow(Map<String, Object?> fields) {
    final row = <String, Object?>{
      'title': fields['title'],
      'body': fields['body'],
      'category_id': fields['categoryId'],
      'tags': fields['tagLabels'],
      'is_favourite': fields['isFavourite'],
      'is_pinned': fields['isPinned'],
      'is_archived': fields['isArchived'],
      'was_captured_by_voice': fields['wasCapturedByVoice'],
    };

    // A null column would clear a value the server already holds, so only
    // the keys the payload actually carries are sent.
    row.removeWhere((_, value) => value == null);
    return row;
  }

  RemoteNote _toRemoteNote(Map<String, dynamic> row) {
    final tags = row['tags'];
    // The remote column is a jsonb array of label strings — the same shape
    // the write path sends. A row written by an older client may hold
    // objects with a `label` key, so both are read.
    final tagLabels = tags is List<dynamic>
        ? tags
              .map(
                (tag) => switch (tag) {
                  String() => tag,
                  Map<String, dynamic>() => tag['label'],
                  _ => null,
                },
              )
              .whereType<String>()
              .toList()
        : const <String>[];

    return RemoteNote(
      id: row['id'] as String,
      title: row['title'] as String? ?? '',
      body: row['body'] as String? ?? '',
      categoryId: row['category_id'] as String?,
      tagLabels: tagLabels,
      isFavourite: row['is_favourite'] as bool? ?? false,
      isPinned: row['is_pinned'] as bool? ?? false,
      isArchived: row['is_archived'] as bool? ?? false,
      wasCapturedByVoice: row['was_captured_by_voice'] as bool? ?? false,
      updatedAt: DateTime.parse(row['updated_at'] as String),
    );
  }

  Future<http.Response> _send({
    required String method,
    required String path,
    required String token,
    Map<String, String>? query,
    Map<String, Object?>? body,
    String? prefer,
  }) async {
    final uri = Uri.parse('$baseUrl$path')
        .replace(queryParameters: query?.isEmpty ?? true ? null : query);

    final headers = <String, String>{
      'apikey': anonKey,
      'Authorization': 'Bearer $token',
      'Content-Type': 'application/json',
    };
    if (prefer != null) {
      headers['Prefer'] = prefer;
    }

    try {
      final response = switch (method) {
        'GET' => await httpClient.get(uri, headers: headers).timeout(_timeout),
        'POST' =>
          await httpClient
              .post(uri, headers: headers, body: jsonEncode(body))
              .timeout(_timeout),
        'DELETE' =>
          await httpClient
              .delete(uri, headers: headers, body: jsonEncode(body))
              .timeout(_timeout),
        _ => throw const ApiException(code: 'UNSUPPORTED_METHOD'),
      };

      if (response.statusCode >= 400) {
        // The taxonomy distinguishes a rejected request from an expired
        // session and from a refused permission (AD-18). A 401 must surface
        // as `SessionExpiredException` so the user is sent to sign-in with
        // their local data preserved, rather than shown a generic API error.
        switch (response.statusCode) {
          case 401:
            throw const SessionExpiredException();
          case 403:
            throw const PermissionDeniedException(permission: 'notes');
          default:
            throw ApiException(code: 'http_${response.statusCode}');
        }
      }

      return response;
    } on NetworkException {
      rethrow;
    } on ApiException {
      rethrow;
    } on SessionExpiredException {
      // An expired session is a taxonomy type of its own. It must survive
      // the catch below, or the user would see a generic network error and
      // never be sent back to sign-in (AD-18).
      rethrow;
    } on PermissionDeniedException {
      rethrow;
    } on Exception {
      throw const NetworkException(endpoint: 'notes');
    }
  }
}
