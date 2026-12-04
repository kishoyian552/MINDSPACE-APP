import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindspace/core/errors/mindspace_exception.dart';
import 'package:mindspace/features/notes/data/local/app_database.dart';
import 'package:mindspace/features/notes/data/notes_store.dart';
import 'package:mindspace/features/notes/domain/note_repository.dart';

/// Opens an in-memory database with the notes schema.
AppDatabase _openTestDatabase() {
  return AppDatabase.forTesting(NativeDatabase.memory());
}

void main() {
  group('the tag identity', () {
    late AppDatabase database;
    late NotesStore store;

    setUp(() {
      database = _openTestDatabase();
      store = NotesStore(database);
    });

    tearDown(() async {
      await database.close();
    });

    test('a tag id is a uuid', () async {
      await store.create(
        id: 'note-1',
        title: 'Note',
        body: 'Body',
        tagLabels: ['work'],
      );

      final rows = await database.select(database.tags).get();
      expect(rows, hasLength(1));

      // A device-generated UUIDv7, like every other id in the app (AD-11).
      final pattern = RegExp(
        r'^[0-9a-f]{8}-[0-9a-f]{4}-7[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
      );
      expect(pattern.hasMatch(rows.single.id), isTrue);
    });

    test('a non-latin label is its own tag', () async {
      await store.create(
        id: 'note-1',
        title: 'Note',
        body: 'Body',
        tagLabels: ['工作'],
      );
      await store.create(
        id: 'note-2',
        title: 'Another',
        body: 'Body',
        tagLabels: ['work'],
      );

      // A slug collapsed every non-latin label onto the same empty id, so
      // '工作' and 'work' would have been one row and the second silently
      // dropped.
      final rows = await database.select(database.tags).get();
      expect(rows, hasLength(2));

      final ids = rows.map((row) => row.id).toSet();
      expect(ids, hasLength(2));
    });

    test('labels differing only in case are distinct tags', () async {
      await store.create(
        id: 'note-1',
        title: 'Note',
        body: 'Body',
        tagLabels: ['Work'],
      );
      await store.create(
        id: 'note-2',
        title: 'Another',
        body: 'Body',
        tagLabels: ['work'],
      );

      final rows = await database.select(database.tags).get();
      expect(rows, hasLength(2));
    });

    test('the same label twice on one note is one tag', () async {
      await store.create(
        id: 'note-1',
        title: 'Note',
        body: 'Body',
        tagLabels: ['work', 'work'],
      );

      final rows = await database.select(database.tags).get();
      expect(rows, hasLength(1));

      final joins = await database.select(database.noteTags).get();
      expect(joins, hasLength(1));
    });

    test('a known label reuses the row it already has', () async {
      await store.create(
        id: 'note-1',
        title: 'Note',
        body: 'Body',
        tagLabels: ['work'],
      );
      final first = (await database.select(database.tags).get()).single.id;

      await store.create(
        id: 'note-2',
        title: 'Another',
        body: 'Body',
        tagLabels: ['work'],
      );

      final rows = await database.select(database.tags).get();
      expect(rows, hasLength(1));
      expect(rows.single.id, first);
    });

    test('a created tag is readable through the store', () async {
      final tag = await store.createTag(label: 'work');

      final tags = await store.tags();
      // A tag that no note carries is an orphan, and the picker does not
      // offer orphans.
      expect(tags, isEmpty);
      expect(tag.label, 'work');
    });

    test('a duplicate tag label is refused', () async {
      await store.createTag(label: 'work');

      await expectLater(
        store.createTag(label: 'work'),
        throwsA(isA<StorageException>()),
      );
    });

    test('removing a tag from a note removes it from the store', () async {
      await store.create(
        id: 'note-1',
        title: 'Note',
        body: 'Body',
        tagLabels: ['work', 'ideas'],
      );
      expect(await store.tags(), hasLength(2));

      await store.update('note-1', tagLabels: ['work']);

      // The orphan is pruned, so the picker does not keep offering a tag no
      // note carries.
      final tags = await store.tags();
      expect(tags, hasLength(1));
      expect(tags.single.label, 'work');
    });

    test('a tag shared by two notes survives one losing it', () async {
      await store.create(
        id: 'note-1',
        title: 'Note',
        body: 'Body',
        tagLabels: ['work'],
      );
      await store.create(
        id: 'note-2',
        title: 'Another',
        body: 'Body',
        tagLabels: ['work'],
      );

      await store.update('note-1', tagLabels: const []);

      final tags = await store.tags();
      expect(tags, hasLength(1));
    });
  });

  group('the tag filter', () {
    late AppDatabase database;
    late NotesStore store;

    setUp(() {
      database = _openTestDatabase();
      store = NotesStore(database);
    });

    tearDown(() async {
      await database.close();
    });

    test('a tag filter narrows the list', () async {
      await store.create(
        id: 'note-1',
        title: 'A work note',
        body: 'Body',
        tagLabels: ['work'],
      );
      await store.create(
        id: 'note-2',
        title: 'A home note',
        body: 'Body',
        tagLabels: ['home'],
      );

      final work = (await store.tags()).firstWhere(
        (tag) => tag.label == 'work',
      );

      final filtered = await store.list(NoteQuery(tagIds: [work.id]));

      expect(filtered, hasLength(1));
      expect(filtered.single.id, 'note-1');
    });

    test('a tag filter means every named tag', () async {
      await store.create(
        id: 'note-1',
        title: 'Both',
        body: 'Body',
        tagLabels: ['work', 'ideas'],
      );
      await store.create(
        id: 'note-2',
        title: 'Only work',
        body: 'Body',
        tagLabels: ['work'],
      );

      final tags = await store.tags();
      final work = tags.firstWhere((tag) => tag.label == 'work');
      final ideas = tags.firstWhere((tag) => tag.label == 'ideas');

      final filtered = await store.list(NoteQuery(tagIds: [work.id, ideas.id]));

      // Only the note carrying **both** tags comes back.
      expect(filtered, hasLength(1));
      expect(filtered.single.id, 'note-1');
    });

    test('a tag filter combined with a text filter narrows further', () async {
      await store.create(
        id: 'note-1',
        title: 'Work ideas',
        body: 'Body',
        tagLabels: ['work'],
      );
      await store.create(
        id: 'note-2',
        title: 'Work plans',
        body: 'Body',
        tagLabels: ['work'],
      );

      final work = (await store.tags()).first;
      final filtered = await store.list(
        NoteQuery(text: 'ideas', tagIds: [work.id]),
      );

      expect(filtered, hasLength(1));
      expect(filtered.single.id, 'note-1');
    });

    test('a summary carries the category id', () async {
      final category = await store.createCategory(label: 'Work');
      await store.create(
        id: 'note-1',
        title: 'Note',
        body: 'Body',
        categoryId: category.id,
      );

      final summaries = await store.list(NoteQuery());

      // The id is what a card tap needs to start a category filter.
      expect(summaries.single.categoryId, category.id);
      expect(summaries.single.categoryLabel, 'Work');
    });
  });
}
