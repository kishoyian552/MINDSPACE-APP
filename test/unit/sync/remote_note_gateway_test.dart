import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mindspace/core/errors/mindspace_exception.dart';
import 'package:mindspace/features/sync/data/remote_note_gateway_impl.dart';

/// A fake HTTP client that answers with a fixed status and body.
class _FakeHttpClient extends http.BaseClient {
  _FakeHttpClient({this.status = 200, this.body = '[]'});

  /// The status the next request answers with.
  final int status;

  /// The body the next request answers with.
  final String body;

  /// The requests that were made.
  final List<http.BaseRequest> requests = [];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    requests.add(request);
    return http.StreamedResponse(
      Stream<List<int>>.value(body.codeUnits),
      status,
    );
  }
}

/// A client that always fails, standing in for a dead network.
class _UnreachableClient extends http.BaseClient {
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    throw const SocketExceptionStub();
  }
}

/// A transport failure, so the gateway's own catch is exercised.
class SocketExceptionStub implements Exception {
  const SocketExceptionStub();
}

RemoteNoteGatewayImpl _gateway(http.Client client, {String? token}) {
  return RemoteNoteGatewayImpl(
    baseUrl: 'https://project.supabase.co',
    anonKey: 'anon-key',
    accessToken: () async => token,
    httpClient: client,
  );
}

void main() {
  group('the remote note gateway', () {
    test('a request without a session raises the auth error', () async {
      final client = _FakeHttpClient();

      // The drain's honest behaviour when nobody is signed in: the entry
      // stays claimable rather than being written blind.
      await expectLater(
        _gateway(client).upsertNote(
          entryId: 'entry-1',
          noteId: 'note-1',
          fields: const {'title': 'A note'},
        ),
        throwsA(isA<AuthRequiredException>()),
      );
      expect(client.requests, isEmpty);
    });

    test('a 401 raises the expired-session error', () async {
      final client = _FakeHttpClient(status: 401);

      // AD-18: an expired session redirects to sign-in, preserving the local
      // data. A generic API error would leave the user on a dead end.
      await expectLater(
        _gateway(client, token: 'expired-token').upsertNote(
          entryId: 'entry-1',
          noteId: 'note-1',
          fields: const {'title': 'A note'},
        ),
        throwsA(isA<SessionExpiredException>()),
      );
    });

    test('a 403 raises the permission error', () async {
      final client = _FakeHttpClient(status: 403);

      await expectLater(
        _gateway(client, token: 'token').upsertNote(
          entryId: 'entry-1',
          noteId: 'note-1',
          fields: const {'title': 'A note'},
        ),
        throwsA(
          isA<PermissionDeniedException>().having(
            (e) => e.permission,
            'permission',
            'notes',
          ),
        ),
      );
    });

    test('any other failure raises the api error', () async {
      final client = _FakeHttpClient(status: 500);

      await expectLater(
        _gateway(client, token: 'token').upsertNote(
          entryId: 'entry-1',
          noteId: 'note-1',
          fields: const {'title': 'A note'},
        ),
        throwsA(isA<ApiException>().having((e) => e.code, 'code', 'http_500')),
      );
    });

    test('a transport failure raises the network error', () async {
      await expectLater(
        _gateway(_UnreachableClient(), token: 'token').upsertNote(
          entryId: 'entry-1',
          noteId: 'note-1',
          fields: const {'title': 'A note'},
        ),
        throwsA(isA<NetworkException>()),
      );
    });

    test(
      'a successful write carries the session token and the anon key',
      () async {
        final client = _FakeHttpClient();

        await _gateway(client, token: 'token').upsertNote(
          entryId: 'entry-1',
          noteId: 'note-1',
          fields: const {'title': 'A note'},
        );

        final request = client.requests.single as http.Request;
        expect(request.headers['Authorization'], 'Bearer token');
        expect(request.headers['apikey'], 'anon-key');
        expect(request.url.path, '/rest/v1/notes');
      },
    );

    test('the write sends the remote table\'s column names', () async {
      final client = _FakeHttpClient();

      // The outbox payload is camelCase, because it is the local entity's
      // shape. The remote table is snake_case, because that is what the
      // read path and the migration use.
      await _gateway(client, token: 'token').upsertNote(
        entryId: 'entry-1',
        noteId: 'note-1',
        fields: const {
          'title': 'A note',
          'body': 'The body',
          'categoryId': 'category-1',
          'tagLabels': ['work', 'idea'],
          'isFavourite': true,
          'isPinned': false,
          'isArchived': false,
          'wasCapturedByVoice': true,
          'updatedAt': '2026-11-30T10:00:00.000Z',
        },
      );

      final body = jsonDecode(
        (client.requests.single as http.Request).body,
      ) as Map<String, dynamic>;

      expect(body['category_id'], 'category-1');
      expect(body['tags'], ['work', 'idea']);
      expect(body['was_captured_by_voice'], isTrue);
      expect(body['is_favourite'], isTrue);
      expect(body['id'], 'note-1');
      expect(body['idempotency_key'], 'entry-1');

      // The device's own clock is never sent: the remote row's timestamp
      // is stamped by the database server (AD-9).
      expect(body.containsKey('updatedAt'), isFalse);
      expect(body.containsKey('updated_at'), isFalse);
    });

    test('a null column is not sent, so it is not cleared', () async {
      final client = _FakeHttpClient();

      await _gateway(client, token: 'token').upsertNote(
        entryId: 'entry-1',
        noteId: 'note-1',
        fields: const {
          'title': 'A note',
          'body': 'The body',
          'categoryId': null,
        },
      );

      final body = jsonDecode(
        (client.requests.single as http.Request).body,
      ) as Map<String, dynamic>;

      expect(body.containsKey('category_id'), isFalse);
    });

    test('a tombstoned remote row never reaches the applier', () async {
      final client = _FakeHttpClient(
        body:
            '[{"id":"note-1","title":"Deleted","body":"Gone",'
            '"updated_at":"2026-11-30T10:00:00.000Z","deleted_at":'
            '"2026-11-30T10:00:00.000Z","tags":[]}]',
      );

      final rows = await _gateway(client, token: 'token').changedSince(null);

      // A tombstoned row is a deleted note. Letting it through would
      // resurrect the note AD-27 forbids.
      expect(rows, isEmpty);
    });

    test('a live remote row comes through', () async {
      final client = _FakeHttpClient(
        body:
            '[{"id":"note-1","title":"Live","body":"Here",'
            '"updated_at":"2026-11-30T10:00:00.000Z","deleted_at":null,'
            '"tags":["work"]}]',
      );

      final rows = await _gateway(client, token: 'token').changedSince(null);

      expect(rows, hasLength(1));
      expect(rows.first.id, 'note-1');
      expect(rows.first.title, 'Live');
      expect(rows.first.tagLabels, ['work']);
    });

    test('the enumeration leaves out the tombstoned rows', () async {
      final client = _FakeHttpClient(
        body:
            '[{"id":"note-1","deleted_at":null},'
            '{"id":"note-2","deleted_at":"2026-11-30T10:00:00.000Z"}]',
      );

      final ids = await _gateway(client, token: 'token').remoteNoteIds();

      expect(ids, ['note-1']);
    });
  });
}
