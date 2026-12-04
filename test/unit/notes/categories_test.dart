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
  group('the category write path', () {
    late AppDatabase database;
    late NotesStore store;

    setUp(() {
      database = _openTestDatabase();
      store = NotesStore(database);
    });

    tearDown(() async {
      await database.close();
    });

    test(
      'a created category is readable and carries a device-minted id',
      () async {
        final category = await store.createCategory(label: 'Work');

        final rows = await database.select(database.categories).get();
        expect(rows, hasLength(1));
        expect(rows.single.label, 'Work');

        final read = await store.categories();
        expect(read, hasLength(1));
        expect(read.single.id, category.id);
        expect(read.single.label, 'Work');
      },
    );

    test('a category id is a uuid', () async {
      final category = await store.createCategory(label: 'Work');

      // A device-generated UUIDv7, like every other id in the app (AD-11).
      final pattern = RegExp(
        r'^[0-9a-f]{8}-[0-9a-f]{4}-7[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
      );
      expect(pattern.hasMatch(category.id), isTrue);
    });

    test('two labels differing only in case are distinct categories', () async {
      await store.createCategory(label: 'Work');
      await store.createCategory(label: 'work');

      // A slug would collapse these into one id. A UUIDv7 does not.
      final rows = await database.select(database.categories).get();
      expect(rows, hasLength(2));
    });

    test('a duplicate label is refused', () async {
      await store.createCategory(label: 'Work');

      await expectLater(
        store.createCategory(label: 'Work'),
        throwsA(isA<StorageException>()),
      );

      // The refusal is a typed error, not a second row.
      final rows = await database.select(database.categories).get();
      expect(rows, hasLength(1));
    });

    test('an empty label is refused', () async {
      await expectLater(
        store.createCategory(label: '   '),
        throwsA(isA<StorageException>()),
      );
    });

    test('a renamed category carries the new label', () async {
      final category = await store.createCategory(label: 'Work');

      final renamed = await store.renameCategory(category.id, label: 'Home');

      expect(renamed.label, 'Home');
      final read = await store.categories();
      expect(read.single.label, 'Home');
    });

    test('renaming to a taken label is refused', () async {
      await store.createCategory(label: 'Work');
      final second = await store.createCategory(label: 'Home');

      await expectLater(
        store.renameCategory(second.id, label: 'Work'),
        throwsA(isA<StorageException>()),
      );
    });

    test('renaming a category to its own label is allowed', () async {
      final category = await store.createCategory(label: 'Work');

      final renamed = await store.renameCategory(category.id, label: 'Work');

      expect(renamed.label, 'Work');
    });

    test('an unused category is deleted', () async {
      final category = await store.createCategory(label: 'Work');

      await store.deleteCategory(category.id);

      final rows = await database.select(database.categories).get();
      expect(rows, isEmpty);
    });

    test('a category that notes use is not deleted', () async {
      final category = await store.createCategory(label: 'Work');
      await store.create(
        id: 'note-1',
        title: 'Note',
        body: 'Body',
        categoryId: category.id,
      );

      // The schema declares no foreign keys, so deleting the category would
      // leave the note pointing at a dead id and its label would resolve to
      // nothing. The person is told how many notes use it.
      await expectLater(
        store.deleteCategory(category.id),
        throwsA(
          isA<StorageException>().having(
            (e) => e.operation,
            'operation',
            'delete_category_in_use',
          ),
        ),
      );

      final rows = await database.select(database.categories).get();
      expect(rows, hasLength(1));
    });

    test("a note's category resolves to its label", () async {
      final category = await store.createCategory(label: 'Work');

      await store.create(
        id: 'note-1',
        title: 'Note',
        body: 'Body',
        categoryId: category.id,
      );

      final note = await store.byIdAsNote('note-1');
      expect(note!.categoryId, category.id);
      expect(note.categoryLabel, 'Work');
    });

    test('a renamed category changes the label the note shows', () async {
      final category = await store.createCategory(label: 'Work');
      await store.create(
        id: 'note-1',
        title: 'Note',
        body: 'Body',
        categoryId: category.id,
      );

      await store.renameCategory(category.id, label: 'Home');

      final note = await store.byIdAsNote('note-1');
      expect(note!.categoryLabel, 'Home');
    });

    test('the counts report how many categories exist', () async {
      await store.createCategory(label: 'Work');
      await store.createCategory(label: 'Home');

      final counts = await store.counts();

      expect(counts.categories, 2);
    });

    test('the category filter narrows the list', () async {
      final work = await store.createCategory(label: 'Work');
      final home = await store.createCategory(label: 'Home');
      await store.create(
        id: 'note-1',
        title: 'A work note',
        body: 'Body',
        categoryId: work.id,
      );
      await store.create(
        id: 'note-2',
        title: 'A home note',
        body: 'Body',
        categoryId: home.id,
      );
      await store.create(id: 'note-3', title: 'No category', body: 'Body');

      final filtered = await store.list(NoteQuery(categoryId: work.id));

      expect(filtered, hasLength(1));
      expect(filtered.single.id, 'note-1');
    });

    test('a category write enqueues no outbox entry', () async {
      // The outbox is note-keyed. A category row's existence does not reach
      // the cloud, and nothing claims that it does.
      await store.createCategory(label: 'Work');

      final entries = await database.select(database.outboxEntries).get();
      expect(entries, isEmpty);
    });
  });
}
