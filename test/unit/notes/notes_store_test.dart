import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindspace/features/notes/data/local/app_database.dart';
import 'package:mindspace/features/notes/data/notes_store.dart';
import 'package:mindspace/features/notes/domain/note_repository.dart';

/// Opens an in-memory database with the notes schema.
AppDatabase _openTestDatabase() {
  return AppDatabase.forTesting(NativeDatabase.memory());
}

void main() {
  late AppDatabase database;
  late NotesStore store;

  setUp(() {
    database = _openTestDatabase();
    store = NotesStore(database);
  });

  tearDown(() async {
    await database.close();
  });

  group('notes store writes', () {
    test('a created note is readable and carries a device-minted id', () async {
      final note = await store.create(
        id: '0198f000-0000-7000-8000-000000000001',
        title: 'Shopping list',
        body: 'Bread and coffee',
      );

      expect(note.id, '0198f000-0000-7000-8000-000000000001');
      expect(note.title, 'Shopping list');

      final read = await store.byIdAsNote(note.id);
      expect(read, isNotNull);
      expect(read!.body, 'Bread and coffee');
    });

    test('a create enqueues exactly one outbox entry', () async {
      await store.create(id: 'note-1', title: 'Note', body: 'Body');

      final entries = await database.select(database.outboxEntries).get();
      expect(entries, hasLength(1));
      expect(entries.single.noteId, 'note-1');
      expect(entries.single.operation, 'upsert');
      expect(entries.single.state, 'pending');
    });

    test('an update enqueues another outbox entry', () async {
      await store.create(id: 'note-1', title: 'Note', body: 'Body');
      await store.update('note-1', title: 'Changed', body: 'New body');

      final entries = await database.select(database.outboxEntries).get();
      expect(entries, hasLength(2));

      final read = await store.byIdAsNote('note-1');
      expect(read!.title, 'Changed');
      expect(read.body, 'New body');
    });

    test('a delete removes the note and enqueues a tombstone', () async {
      await store.create(id: 'note-1', title: 'Note', body: 'Body');
      await store.delete('note-1');

      final read = await store.byIdAsNote('note-1');
      expect(read, isNull);

      final entries = await database.select(database.outboxEntries).get();
      expect(entries, hasLength(2));

      final tombstone = entries.last;
      expect(tombstone.operation, 'delete');
      expect(tombstone.noteId, 'note-1');
      expect(tombstone.payload, contains('deletedAt'));
    });

    test('the favourite flag is settable and removable', () async {
      await store.create(id: 'note-1', title: 'Note', body: 'Body');

      final favourited = await store.setFavourite('note-1', true);
      expect(favourited.isFavourite, isTrue);

      final cleared = await store.setFavourite('note-1', false);
      expect(cleared.isFavourite, isFalse);
    });

    test(
      'the pinned flag is settable independently of the favourite',
      () async {
        await store.create(id: 'note-1', title: 'Note', body: 'Body');

        final pinned = await store.setPinned('note-1', true);
        expect(pinned.isPinned, isTrue);
        expect(pinned.isFavourite, isFalse);
      },
    );

    test('the archived flag is settable', () async {
      await store.create(id: 'note-1', title: 'Note', body: 'Body');

      final archived = await store.setArchived('note-1', true);
      expect(archived.isArchived, isTrue);
    });

    test('tags are stored and read back', () async {
      final note = await store.create(
        id: 'note-1',
        title: 'Note',
        body: 'Body',
        tagLabels: ['work', 'ideas'],
      );

      expect(note.tagLabels, containsAll(['work', 'ideas']));

      final read = await store.byIdAsNote('note-1');
      expect(read!.tagLabels, containsAll(['work', 'ideas']));
    });

    test('a write to a missing note is a typed storage failure', () async {
      await expectLater(
        store.update('missing', title: 'x'),
        throwsA(isA<Exception>()),
      );
    });
  });

  group('notes store reads', () {
    test('search matches the title and the body', () async {
      await store.create(id: 'note-1', title: 'Groceries', body: 'Bread');
      await store.create(id: 'note-2', title: 'Ideas', body: 'A new app');

      final byTitle = await store.search('Grocer');
      expect(byTitle.map((n) => n.id), contains('note-1'));

      final byBody = await store.search('app');
      expect(byBody.map((n) => n.id), contains('note-2'));
    });

    test('an empty search returns nothing rather than everything', () async {
      await store.create(id: 'note-1', title: 'Note', body: 'Body');

      final results = await store.search('   ');
      expect(results, isEmpty);
    });

    test('the list is filtered by the favourite flag', () async {
      await store.create(id: 'note-1', title: 'Plain', body: 'Body');
      await store.create(id: 'note-2', title: 'Saved', body: 'Body');
      await store.setFavourite('note-2', true);

      final results = await store.list(const NoteQuery(isFavourite: true));
      expect(results.map((n) => n.id), ['note-2']);
    });

    test('the list is filtered by the voice-captured flag', () async {
      await store.create(id: 'note-1', title: 'Typed', body: 'Body');
      await store.create(
        id: 'note-2',
        title: 'Spoken',
        body: 'Body',
        wasCapturedByVoice: true,
      );

      final results = await store.list(
        const NoteQuery(wasCapturedByVoice: true),
      );
      expect(results.map((n) => n.id), ['note-2']);
    });

    test('the counts reflect what is stored', () async {
      await store.create(id: 'note-1', title: 'Note', body: 'Body');
      await store.create(
        id: 'note-2',
        title: 'Spoken',
        body: 'Body',
        wasCapturedByVoice: true,
      );
      await store.setFavourite('note-2', true);

      final counts = await store.counts();
      expect(counts.all, 2);
      expect(counts.saved, 1);
      expect(counts.recentlyCaptured, 1);
    });

    test('a note survives a close and reopen', () async {
      // A file-backed database is what proves durability — an in-memory one
      // is discarded with the connection.
      final directory = await Directory.systemTemp.createTemp('mindspace_test');
      addTearDown(() => directory.delete(recursive: true));

      final file = File('${directory.path}/mindspace.sqlite');
      final first = AppDatabase.forTesting(NativeDatabase(file));
      final firstStore = NotesStore(first);

      await firstStore.create(
        id: 'note-1',
        title: 'Durable',
        body: 'Still here',
      );
      await first.close();

      final reopened = AppDatabase.forTesting(NativeDatabase(file));
      addTearDown(reopened.close);

      final rows = await reopened.select(reopened.noteRows).get();
      expect(rows, hasLength(1));
      expect(rows.single.title, 'Durable');
      expect(rows.single.body, 'Still here');
    });
  });
}
