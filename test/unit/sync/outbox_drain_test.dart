import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindspace/core/errors/mindspace_exception.dart';
import 'package:mindspace/features/notes/data/local/app_database.dart';
import 'package:mindspace/features/notes/data/notes_store.dart';
import 'package:mindspace/features/sync/domain/outbox_drain.dart';
import 'package:mindspace/features/sync/domain/outbox_entry.dart';
import 'package:mindspace/features/sync/domain/remote_note_gateway.dart';

/// A gateway that records what it was asked to do.
///
/// It can be told to fail, so a failed drain can be observed leaving its
/// entry claimable (AD-10).
class FakeRemoteNoteGateway implements RemoteNoteGateway {
  FakeRemoteNoteGateway();

  /// The upserts the drain performed, keyed on the outbox entry id.
  final List<UpsertCall> upserts = [];

  /// The deletes the drain performed.
  final List<DeleteCall> deletes = [];

  /// The remote rows the pull returns.
  List<RemoteNote> remoteRows = const [];

  /// When set, every call raises this exception.
  Object? failure;

  /// When set, the first [failuresBeforeSuccess] calls raise [failure] and
  /// the rest succeed. A failure on one entry must not stop the next one
  /// from draining.
  int? failuresBeforeSuccess;

  @override
  Future<void> upsertNote({
    required String entryId,
    required String noteId,
    required Map<String, Object?> fields,
  }) async {
    if (failuresBeforeSuccess != null && failuresBeforeSuccess! > 0) {
      failuresBeforeSuccess = failuresBeforeSuccess! - 1;
      throw failure ?? const NetworkException(endpoint: 'notes');
    }
    if (failure != null) {
      throw failure!;
    }
    upserts.add(UpsertCall(entryId: entryId, noteId: noteId, fields: fields));
  }

  @override
  Future<void> deleteNote({
    required String entryId,
    required String noteId,
    required DateTime deletedAt,
  }) async {
    if (failure != null) {
      throw failure!;
    }
    deletes.add(DeleteCall(entryId: entryId, noteId: noteId));
  }

  @override
  Future<List<RemoteNote>> changedSince(DateTime? since) async {
    if (failure != null) {
      throw failure!;
    }
    return remoteRows;
  }

  @override
  Future<List<String>> remoteNoteIds() async =>
      remoteRows.map((row) => row.id).toList();
}

class UpsertCall {
  const UpsertCall({
    required this.entryId,
    required this.noteId,
    required this.fields,
  });

  final String entryId;
  final String noteId;
  final Map<String, Object?> fields;
}

class DeleteCall {
  const DeleteCall({required this.entryId, required this.noteId});

  final String entryId;
  final String noteId;
}

void main() {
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

  group('outbox drain pushes', () {
    test('a queued note reaches the cloud', () async {
      await store.create(id: 'note-1', title: 'Note', body: 'Body');

      final outcome = await drain.drain();

      expect(outcome.drained, 1);
      expect(outcome.failed, 0);
      expect(gateway.upserts, hasLength(1));
      expect(gateway.upserts.single.noteId, 'note-1');
    });

    test('a drained entry is marked done and leaves the queue', () async {
      await store.create(id: 'note-1', title: 'Note', body: 'Body');

      await drain.drain();

      expect(await store.pendingCount(), 0);
      expect(await store.claimedCount(), 0);
    });

    test('the remote write is keyed on the outbox entry id', () async {
      await store.create(id: 'note-1', title: 'Note', body: 'Body');

      await drain.drain();

      // The key makes the write idempotent, so a retry cannot duplicate it
      // (AD-10).
      final entry = (await store.pending()).firstOrNull;
      expect(entry, isNull);
      expect(gateway.upserts.single.entryId, isNotEmpty);
    });

    test(
      'running the drain twice over the same queue leaves it empty',
      () async {
        await store.create(id: 'note-1', title: 'Note', body: 'Body');

        await drain.drain();
        final second = await drain.drain();

        expect(second.drained, 0);
        expect(gateway.upserts, hasLength(1));
        expect(await store.pendingCount(), 0);
      },
    );

    test('a queued delete propagates as a tombstone', () async {
      await store.create(id: 'note-1', title: 'Note', body: 'Body');
      await store.delete('note-1');

      final outcome = await drain.drain();

      expect(outcome.drained, 2);
      expect(gateway.deletes, hasLength(1));
      expect(gateway.deletes.single.noteId, 'note-1');
    });
  });

  group('outbox drain resumes', () {
    test('a failed entry stays claimable for a retry', () async {
      await store.create(id: 'note-1', title: 'Note', body: 'Body');
      gateway.failure = const NetworkException(endpoint: 'notes');

      final failed = await drain.drain();

      expect(failed.failed, 1);
      expect(failed.drained, 0);
      expect(await store.pendingCount(), 1);
      expect(await store.claimedCount(), 0);
    });

    test('a retry after a failure drains the entry exactly once', () async {
      await store.create(id: 'note-1', title: 'Note', body: 'Body');
      gateway.failure = const NetworkException(endpoint: 'notes');
      await drain.drain();

      gateway.failure = null;
      final retried = await drain.drain();

      expect(retried.drained, 1);
      expect(gateway.upserts, hasLength(1));
      expect(await store.pendingCount(), 0);
    });

    test(
      'a failed entry keeps its queue id, so the retry is idempotent',
      () async {
        await store.create(id: 'note-1', title: 'Note', body: 'Body');
        final before = (await store.pending()).single.id;

        gateway.failure = const NetworkException(endpoint: 'notes');
        await drain.drain();
        gateway.failure = null;
        await drain.drain();

        final after = (await store.pending()).firstOrNull;
        expect(after, isNull);
        expect(gateway.upserts.single.entryId, before);
      },
    );

    test('a failed entry does not stop the drain from finishing', () async {
      await store.create(id: 'note-1', title: 'One', body: 'Body');
      await store.create(id: 'note-2', title: 'Two', body: 'Body');

      gateway.failure = const NetworkException(endpoint: 'notes');
      final outcome = await drain.drain();

      // The drain terminates rather than spinning on the failing entry.
      expect(outcome.failed, 2);
      expect(outcome.drained, 0);
    });

    test('a failed entry does not block a later entry from draining', () async {
      await store.create(id: 'note-1', title: 'One', body: 'Body');
      await store.create(id: 'note-2', title: 'Two', body: 'Body');

      // The first entry's push fails; the second must still be attempted.
      gateway.failuresBeforeSuccess = 1;

      final outcome = await drain.drain();

      expect(outcome.failed, 1);
      expect(outcome.drained, 1);
      expect(gateway.upserts, hasLength(1));
    });
  });

  group('outbox drain is single-flight', () {
    test('two concurrent drains perform one round of writes', () async {
      await store.create(id: 'note-1', title: 'Note', body: 'Body');

      final first = drain.drain();
      final second = drain.drain();

      await Future.wait([first, second]);

      // The second call joined the drain already running, so the entry was
      // written once (AD-26).
      expect(gateway.upserts, hasLength(1));
    });

    test('two drains over two entries write each entry once', () async {
      await store.create(id: 'note-1', title: 'One', body: 'Body');
      await store.create(id: 'note-2', title: 'Two', body: 'Body');

      await Future.wait([drain.drain(), drain.drain()]);

      expect(gateway.upserts, hasLength(2));
      expect(gateway.upserts.map((call) => call.noteId).toSet(), {
        'note-1',
        'note-2',
      });
    });
  });

  group('outbox drain pulls', () {
    test('an unknown remote note is imported under its original id', () async {
      gateway.remoteRows = [
        RemoteNote(
          id: 'remote-1',
          title: 'From elsewhere',
          body: 'Body',
          updatedAt: DateTime.utc(2026, 11, 29),
        ),
      ];

      final outcome = await drain.drain();

      expect(outcome.pulled, 1);
      final note = await store.byIdAsNote('remote-1');
      expect(note, isNotNull);
      expect(note!.title, 'From elsewhere');
    });

    test('an imported remote note does not enqueue an outbox entry', () async {
      gateway.remoteRows = [
        RemoteNote(
          id: 'remote-1',
          title: 'From elsewhere',
          body: 'Body',
          updatedAt: DateTime.utc(2026, 11, 29),
        ),
      ];

      await drain.drain();

      // The remote row is already the cloud's state, so it is not a local
      // write and enqueues nothing (AD-3).
      expect(await store.pendingCount(), 0);
    });

    test('a pending tombstone outranks a remote row for the same id', () async {
      await store.create(id: 'note-1', title: 'Note', body: 'Body');
      await store.delete('note-1');

      gateway.remoteRows = [
        RemoteNote(
          id: 'note-1',
          title: 'Resurrected',
          body: 'Body',
          updatedAt: DateTime.utc(2026, 11, 30),
        ),
      ];

      final outcome = await drain.drain();

      expect(outcome.skipped, 1);
      // The local note stays deleted (AD-27).
      expect(await store.byIdAsNote('note-1'), isNull);
    });

    test(
      'a remote row arriving after the tombstone drained is a conflict',
      () async {
        await store.create(id: 'note-1', title: 'Note', body: 'Body');
        await store.delete('note-1');
        await drain.drain();

        gateway.remoteRows = [
          RemoteNote(
            id: 'note-1',
            title: 'Edited elsewhere',
            body: 'Body',
            updatedAt: DateTime.utc(2026, 11, 30),
          ),
        ];

        final outcome = await drain.drain();

        expect(outcome.conflicts, 1);
        final conflicts = await store.forNote('note-1');
        expect(conflicts, hasLength(1));
        expect(conflicts.single.resolutionKind, 'delete_vs_update');
        // The note is not silently re-created (AD-27).
        expect(await store.byIdAsNote('note-1'), isNull);
      },
    );
  });

  group('conflict resolution keeps both versions', () {
    test(
      'a divergent edit records a conflict and keeps the local version',
      () async {
        await store.create(id: 'note-1', title: 'Local', body: 'Local body');

        // The device reconciles the note once, so it has a baseline.
        gateway.remoteRows = [
          RemoteNote(
            id: 'note-1',
            title: 'Remote',
            body: 'Remote body',
            updatedAt: DateTime.utc(2026, 11, 29, 12),
          ),
        ];
        await drain.drain();

        // The local note then changes, and a newer remote row arrives.
        await store.update(
          'note-1',
          title: 'Local edit',
          body: 'Local edit body',
        );
        gateway.remoteRows = [
          RemoteNote(
            id: 'note-1',
            title: 'Remote edit',
            body: 'Remote edit body',
            updatedAt: DateTime.utc(2026, 11, 29, 18),
          ),
        ];

        final outcome = await drain.drain();

        expect(outcome.conflicts, 1);
        final conflicts = await store.forNote('note-1');
        expect(conflicts, hasLength(1));
        expect(conflicts.single.resolutionKind, 'content');
        expect(conflicts.single.conflictingVersion, contains('Local edit'));
        expect(conflicts.single.survivingVersion, contains('Remote edit'));
      },
    );

    test('the surviving version is written to the live note', () async {
      await store.create(id: 'note-1', title: 'Local', body: 'Local body');

      gateway.remoteRows = [
        RemoteNote(
          id: 'note-1',
          title: 'Remote',
          body: 'Remote body',
          updatedAt: DateTime.utc(2026, 11, 29, 12),
        ),
      ];
      await drain.drain();

      await store.update(
        'note-1',
        title: 'Local edit',
        body: 'Local edit body',
      );
      gateway.remoteRows = [
        RemoteNote(
          id: 'note-1',
          title: 'Remote edit',
          body: 'Remote edit body',
          updatedAt: DateTime.utc(2026, 11, 29, 18),
        ),
      ];
      await drain.drain();

      final note = await store.byIdAsNote('note-1');
      expect(note!.title, 'Remote edit');
    });

    test('the conflict is counted as unresolved', () async {
      await store.create(id: 'note-1', title: 'Local', body: 'Local body');

      gateway.remoteRows = [
        RemoteNote(
          id: 'note-1',
          title: 'Remote',
          body: 'Remote body',
          updatedAt: DateTime.utc(2026, 11, 29, 12),
        ),
      ];
      await drain.drain();

      await store.update(
        'note-1',
        title: 'Local edit',
        body: 'Local edit body',
      );
      gateway.remoteRows = [
        RemoteNote(
          id: 'note-1',
          title: 'Remote edit',
          body: 'Remote edit body',
          updatedAt: DateTime.utc(2026, 11, 29, 18),
        ),
      ];
      await drain.drain();

      expect(await store.unresolvedCount(), 1);
    });

    test('a remote row with the same content is not a conflict', () async {
      await store.create(id: 'note-1', title: 'Same', body: 'Same body');

      gateway.remoteRows = [
        RemoteNote(
          id: 'note-1',
          title: 'Same',
          body: 'Same body',
          updatedAt: DateTime.utc(2026, 11, 29, 12),
        ),
      ];
      await drain.drain();

      gateway.remoteRows = [
        RemoteNote(
          id: 'note-1',
          title: 'Same',
          body: 'Same body',
          updatedAt: DateTime.utc(2026, 11, 29, 18),
        ),
      ];
      final outcome = await drain.drain();

      expect(outcome.conflicts, 0);
      expect(await store.unresolvedCount(), 0);
    });
  });
}
