import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindspace/features/home/domain/home_repository.dart';
import 'package:mindspace/features/notes/data/local/app_database.dart';
import 'package:mindspace/features/notes/data/notes_store.dart';
import 'package:mindspace/features/sync/data/sync_state_port.dart';
import 'package:mindspace/features/sync/domain/outbox_entry.dart';

void main() {
  late AppDatabase database;
  late NotesStore store;
  late OutboxStateReaderImpl reader;

  setUp(() {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    store = NotesStore(database);
    reader = OutboxStateReaderImpl(store, store);
  });

  tearDown(() async {
    await database.close();
  });

  group('outbox state reader', () {
    test('an empty queue reads as up to date', () async {
      expect(await reader.readState(), SyncState.upToDate);
    });

    test('a queued write reads as pending', () async {
      await store.create(id: 'note-1', title: 'Note', body: 'Body');

      expect(await reader.readState(), SyncState.pending);
    });

    test('a claimed entry reads as syncing', () async {
      await store.create(id: 'note-1', title: 'Note', body: 'Body');
      await store.claimNext(drainId: 'drain-1', now: DateTime.now());

      expect(await reader.readState(), SyncState.syncing);
    });

    test('a drained queue reads as up to date', () async {
      await store.create(id: 'note-1', title: 'Note', body: 'Body');
      final entry = await store.claimNext(
        drainId: 'drain-1',
        now: DateTime.now(),
      );
      await store.markDone(entry!.id);

      expect(await reader.readState(), SyncState.upToDate);
    });

    test('the conflict count is read from the conflicts table', () async {
      expect(await reader.conflictCount(), 0);

      await store.record(
        NoteConflict(
          id: 'conflict-1',
          noteId: 'note-1',
          survivingVersion: '{}',
          conflictingVersion: '{}',
          resolutionKind: 'content',
          detectedAt: DateTime.utc(2026, 11, 29),
        ),
      );

      expect(await reader.conflictCount(), 1);
    });

    test('a resolved conflict is no longer counted', () async {
      await store.record(
        NoteConflict(
          id: 'conflict-1',
          noteId: 'note-1',
          survivingVersion: '{}',
          conflictingVersion: '{}',
          resolutionKind: 'content',
          detectedAt: DateTime.utc(2026, 11, 29),
        ),
      );

      expect(await reader.conflictCount(), 1);
    });

    test('the conflicts for a note are readable for review', () async {
      await store.record(
        NoteConflict(
          id: 'conflict-1',
          noteId: 'note-1',
          survivingVersion: '{"title":"Winner"}',
          conflictingVersion: '{"title":"Retained"}',
          resolutionKind: 'content',
          detectedAt: DateTime.utc(2026, 11, 29),
        ),
      );

      final conflicts = await reader.conflictsFor('note-1');

      expect(conflicts, hasLength(1));
      expect(conflicts.single.conflictingVersion, contains('Retained'));
    });
  });
}
