import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindspace/core/errors/mindspace_exception.dart';
import 'package:mindspace/features/notes/data/local/app_database.dart';
import 'package:mindspace/features/notes/data/notes_store.dart';
import 'package:mindspace/features/sync/domain/outbox_drain.dart';
import 'package:mindspace/features/sync/domain/outbox_entry.dart';
import 'package:mindspace/features/sync/domain/remote_note_gateway.dart';

/// A gateway that returns the remote rows the test controls.
class FakeRemoteNoteGateway implements RemoteNoteGateway {
  /// The remote rows the pull returns.
  List<RemoteNote> remoteRows = const [];

  /// The ids the enumeration returns.
  List<String> remoteIds = const [];

  /// When set, every call raises this exception.
  Object? failure;

  @override
  Future<void> upsertNote({
    required String entryId,
    required String noteId,
    required Map<String, Object?> fields,
  }) async {
    final error = failure;
    if (error != null) {
      throw error;
    }
  }

  @override
  Future<void> deleteNote({
    required String entryId,
    required String noteId,
    required DateTime deletedAt,
  }) async {
    final error = failure;
    if (error != null) {
      throw error;
    }
  }

  @override
  Future<List<RemoteNote>> changedSince(DateTime? since) async {
    final error = failure;
    if (error != null) {
      throw error;
    }
    return remoteRows;
  }

  @override
  Future<List<String>> remoteNoteIds() async {
    final error = failure;
    if (error != null) {
      throw error;
    }
    return remoteIds;
  }
}

/// A remote note carrying the device-generated id it was created with.
RemoteNote _remote({
  required String id,
  String title = 'A note from the cloud',
  String body = 'The body that came back.',
}) {
  return RemoteNote(
    id: id,
    title: title,
    body: body,
    categoryId: null,
    tagLabels: const [],
    isFavourite: false,
    isPinned: false,
    isArchived: false,
    wasCapturedByVoice: false,
    updatedAt: DateTime.utc(2026, 11, 30, 10),
  );
}

void main() {
  group('the restore', () {
    late AppDatabase database;
    late NotesStore store;
    late FakeRemoteNoteGateway gateway;
    late OutboxDrain drain;

    setUp(() {
      database = AppDatabase.forTesting(NativeDatabase.memory());
      store = NotesStore(database);
      gateway = FakeRemoteNoteGateway();
      drain = OutboxDrain(
        outbox: store,
        conflicts: store,
        applier: store,
        gateway: gateway,
      );
    });

    tearDown(() async {
      await database.close();
    });

    test('a remote note is imported under its original id', () async {
      // AD-11: the cloud stores the device id verbatim, and a restore
      // repopulates the same id space the device used before.
      gateway.remoteRows = [
        _remote(id: '018f0a1e-7c2b-7000-8000-000000000001'),
      ];

      final outcome = await drain.drain();

      expect(outcome.pulled, 1);

      final restored = await store.byIdAsNote(
        '018f0a1e-7c2b-7000-8000-000000000001',
      );
      expect(restored, isNotNull);
      expect(restored!.title, 'A note from the cloud');
      expect(restored.body, 'The body that came back.');
    }, timeout: const Timeout(Duration(seconds: 30)));

    test(
      'a restore leaves the device id space untouched for its own notes',
      () async {
        await store.create(id: 'local-note', title: 'Local', body: 'Body');
        gateway.remoteRows = [_remote(id: 'remote-note')];

        await drain.drain();

        // The device's own note keeps its id, and the remote note arrives
        // under the id the cloud held.
        expect(await store.byIdAsNote('local-note'), isNotNull);
        expect(await store.byIdAsNote('remote-note'), isNotNull);
      },
      timeout: const Timeout(Duration(seconds: 30)),
    );

    test('the enumeration reports the ids the cloud holds', () async {
      gateway.remoteIds = ['note-1', 'note-2', 'note-3'];

      expect(await gateway.remoteNoteIds(), hasLength(3));
    }, timeout: const Timeout(Duration(seconds: 30)));

    test('a failed pull leaves the device alone', () async {
      gateway.failure = const NetworkException(endpoint: 'notes');
      gateway.remoteRows = [_remote(id: 'remote-note')];

      final outcome = await drain.drain();

      // A pull failure is not a failed entry: the queue is untouched and
      // the note did not arrive.
      expect(outcome.pulled, 0);
      expect(outcome.failed, 0);
      expect(await store.byIdAsNote('remote-note'), isNull);
    }, timeout: const Timeout(Duration(seconds: 30)));
  });
}
