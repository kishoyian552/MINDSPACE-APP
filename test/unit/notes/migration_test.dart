import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindspace/features/notes/data/local/app_database.dart';

/// Opens an in-memory database with the notes schema.
AppDatabase _openTestDatabase() {
  return AppDatabase.forTesting(NativeDatabase.memory());
}

/// A database that looks like an install created before the unique-label
/// migration.
///
/// Drift runs `onUpgrade` when the stored `user_version` differs from the
/// schema version. The `setup` callback runs when the connection opens —
/// before drift reads the version — so the version is stamped and the
/// version 1 tables are built by hand, the way a real version 2 install
/// looks, with rows in it.
///
/// The version 2 tables — conflicts and note_sync_states — are left out
/// deliberately: drift creates them itself during the upgrade.
AppDatabase _openVersion2Database({required List<String> statements}) {
  final executor = NativeDatabase.memory(
    setup: (database) {
      database.execute('PRAGMA user_version = 2');
      database.execute(
        'CREATE TABLE notes ('
        'id TEXT NOT NULL PRIMARY KEY, '
        "title TEXT NOT NULL DEFAULT '', "
        "body TEXT NOT NULL DEFAULT '', "
        'category_id TEXT, '
        'created_at TEXT NOT NULL, '
        'updated_at TEXT NOT NULL, '
        'is_favourite BOOLEAN NOT NULL DEFAULT 0, '
        'is_pinned BOOLEAN NOT NULL DEFAULT 0, '
        'is_archived BOOLEAN NOT NULL DEFAULT 0, '
        'was_captured_by_voice BOOLEAN NOT NULL DEFAULT 0)',
      );
      database.execute(
        'CREATE TABLE categories ('
        'id TEXT NOT NULL PRIMARY KEY, '
        'label TEXT NOT NULL, '
        'created_at TEXT NOT NULL)',
      );
      database.execute(
        'CREATE TABLE tags ('
        'id TEXT NOT NULL PRIMARY KEY, '
        'label TEXT NOT NULL, '
        'created_at TEXT NOT NULL)',
      );
      database.execute(
        'CREATE TABLE note_tags ('
        'note_id TEXT NOT NULL, '
        'tag_id TEXT NOT NULL, '
        'PRIMARY KEY (note_id, tag_id))',
      );
      for (final statement in statements) {
        database.execute(statement);
      }
    },
  );
  final database = AppDatabase.forTesting(executor);
  addTearDown(database.close);
  return database;
}

/// The names of the unique-label indexes.
Future<List<String>> _uniqueLabelIndexes(AppDatabase database) async {
  final rows = await database
      .customSelect(
        "SELECT name FROM sqlite_master WHERE type = 'index' "
        "AND name IN ('categories_label_unique', 'tags_label_unique')",
      )
      .get();
  return rows.map((row) => row.read<String>('name')).toList();
}

void main() {
  group('the schema migration', () {
    test('a fresh database has the unique label indexes', () async {
      final database = _openTestDatabase();
      addTearDown(database.close);

      // The first query opens the database, which creates the schema.
      await database.select(database.categories).get();

      expect(await _uniqueLabelIndexes(database), hasLength(2));
    });

    test(
      'a version 2 database with data migrates without losing rows',
      () async {
        final database = _openVersion2Database(
          statements: [
            "INSERT INTO categories (id, label, created_at) "
                "VALUES ('cat-1', 'Work', '2026-11-29T10:00:00.000Z')",
            "INSERT INTO tags (id, label, created_at) "
                "VALUES ('tag-1', 'work', '2026-11-29T10:00:00.000Z')",
            "INSERT INTO note_tags (note_id, tag_id) "
                "VALUES ('note-1', 'tag-1')",
          ],
        );

        // The first query opens the database, which runs the migration.
        final migrated = await database.select(database.categories).get();

        expect(migrated, hasLength(1));
        expect(migrated.single.label, 'Work');

        final joins = await database.select(database.noteTags).get();
        expect(joins, hasLength(1));
        expect(joins.single.tagId, 'tag-1');

        expect(await _uniqueLabelIndexes(database), hasLength(2));
      },
    );

    test(
      'a duplicate tag label is collapsed without losing the join rows',
      () async {
        final database = _openVersion2Database(
          statements: [
            "INSERT INTO tags (id, label, created_at) "
                "VALUES ('tag-a', 'work', '2026-11-29T10:00:00.000Z')",
            "INSERT INTO tags (id, label, created_at) "
                "VALUES ('tag-b', 'work', '2026-11-29T11:00:00.000Z')",
            "INSERT INTO note_tags (note_id, tag_id) "
                "VALUES ('note-1', 'tag-b')",
          ],
        );

        final tags = await database.select(database.tags).get();
        final joins = await database.select(database.noteTags).get();

        // One tag row survives, and the note keeps its tag.
        expect(tags, hasLength(1));
        expect(joins, hasLength(1));
        expect(joins.single.tagId, tags.single.id);
      },
    );

    test(
      'a duplicate category is collapsed and the note keeps a category',
      () async {
        final database = _openVersion2Database(
          statements: [
            "INSERT INTO categories (id, label, created_at) "
                "VALUES ('cat-a', 'Work', '2026-11-29T10:00:00.000Z')",
            "INSERT INTO categories (id, label, created_at) "
                "VALUES ('cat-b', 'Work', '2026-11-29T11:00:00.000Z')",
            "INSERT INTO notes (id, title, body, category_id, created_at, updated_at) "
                "VALUES ('note-1', 'Note', 'Body', 'cat-b', "
                "'2026-11-29T10:00:00.000Z', '2026-11-29T10:00:00.000Z')",
          ],
        );

        final categories = await database.select(database.categories).get();
        final notes = await database.select(database.noteRows).get();

        expect(categories, hasLength(1));

        // The note still has a category, and it is the one that survived.
        expect(notes.single.categoryId, categories.single.id);
      },
    );

    test('a note carrying a duplicate category keeps a category', () async {
      final database = _openVersion2Database(
        statements: [
          "INSERT INTO categories (id, label, created_at) "
              "VALUES ('cat-a', 'Work', '2026-11-29T10:00:00.000Z')",
          "INSERT INTO categories (id, label, created_at) "
              "VALUES ('cat-b', 'Work', '2026-11-29T11:00:00.000Z')",
          "INSERT INTO notes (id, title, body, category_id, created_at, updated_at) "
              "VALUES ('note-1', 'Note', 'Body', 'cat-b', "
              "'2026-11-29T10:00:00.000Z', '2026-11-29T10:00:00.000Z')",
        ],
      );

      final notes = await database.select(database.noteRows).get();
      final categories = await database.select(database.categories).get();

      // The note is not left pointing at a deleted row.
      expect(notes.single.categoryId, isNotNull);
      expect(
        categories.map((row) => row.id),
        contains(notes.single.categoryId),
      );
    });
  });
}
