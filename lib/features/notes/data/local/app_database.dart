import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'app_database.g.dart';

/// A note as stored locally.
///
/// The id is a device-generated UUIDv7 and is identical on device and in the
/// cloud (AD-11). Timestamps are UTC ISO-8601 strings.
///
/// The table class is `NoteRows` so drift generates a row class named
/// `NoteRow` — it must not collide with the shared domain `Note` type
/// (AD-28).
class NoteRows extends Table {
  @override
  String get tableName => 'notes';
  TextColumn get id => text()();
  TextColumn get title => text().withDefault(const Constant(''))();
  TextColumn get body => text().withDefault(const Constant(''))();
  TextColumn get categoryId => text().nullable()();
  TextColumn get createdAt => text()();
  TextColumn get updatedAt => text()();
  BoolColumn get isFavourite => boolean().withDefault(const Constant(false))();
  BoolColumn get isPinned => boolean().withDefault(const Constant(false))();
  BoolColumn get isArchived => boolean().withDefault(const Constant(false))();
  BoolColumn get wasCapturedByVoice =>
      boolean().withDefault(const Constant(false))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// A category. Owned by the notes epic (AD-5).
class Categories extends Table {
  TextColumn get id => text()();
  TextColumn get label => text()();
  TextColumn get createdAt => text()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// A tag. Owned by the notes epic (AD-5).
class Tags extends Table {
  TextColumn get id => text()();
  TextColumn get label => text()();
  TextColumn get createdAt => text()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// The join between notes and tags.
class NoteTags extends Table {
  TextColumn get noteId => text()();
  TextColumn get tagId => text()();

  @override
  Set<Column<Object>> get primaryKey => {noteId, tagId};
}

/// The outbox — every local write enqueues here in the same transaction as
/// the write itself (AD-4). Owned by the notes epic (AD-5).
class OutboxEntries extends Table {
  TextColumn get id => text()();
  TextColumn get noteId => text()();
  TextColumn get operation => text()();
  TextColumn get payload => text()();
  TextColumn get state => text().withDefault(const Constant('pending'))();
  TextColumn get enqueuedAt => text()();
  TextColumn get claimedAt => text().nullable()();
  TextColumn get claimedBy => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// A retained conflict — both versions of a note that diverged, kept so
/// nothing is silently dropped (AD-9). Owned by the notes epic (AD-5).
class Conflicts extends Table {
  TextColumn get id => text()();
  TextColumn get noteId => text()();

  /// The surviving version's content, as JSON.
  TextColumn get survivingVersion => text()();

  /// The retained version's content, as JSON.
  TextColumn get conflictingVersion => text()();

  /// `content` when two edits diverged, `delete_vs_update` when a delete met
  /// an update (AD-27).
  TextColumn get resolutionKind => text()();
  TextColumn get detectedAt => text()();
  TextColumn get resolvedAt => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// The last remote timestamp the device reconciled for each note.
///
/// Conflict detection compares two server-stamped values, never the device
/// clock (AD-9). Owned by the notes epic (AD-5).
class NoteSyncStates extends Table {
  TextColumn get noteId => text()();
  TextColumn get lastSeenRemoteUpdatedAt => text()();
  TextColumn get lastSyncedAt => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {noteId};
}

/// The local database.
///
/// The notes epic owns the entire schema, including the outbox (AD-5). No
/// other epic adds a table.
@DriftDatabase(
  tables: [
    NoteRows,
    Categories,
    Tags,
    NoteTags,
    OutboxEntries,
    Conflicts,
    NoteSyncStates,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  /// For tests: an in-memory database.
  AppDatabase.forTesting(super.executor);

  @override
  int get schemaVersion => 3;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      // The unique-label indexes are not part of the drift schema, so a
      // fresh install creates them here rather than through the migration.
      await _createUniqueLabelIndexes();
    },
    // Migrations are append-only: each takes exactly one version step and a
    // merged one is never edited (AD-5).
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        await m.createTable(conflicts);
        await m.createTable(noteSyncStates);
      }
      if (from < 3) {
        await _migrateToUniqueLabels();
      }
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );

  /// Creates the unique-label indexes.
  Future<void> _createUniqueLabelIndexes() async {
    await customStatement(
      'CREATE UNIQUE INDEX IF NOT EXISTS categories_label_unique '
      'ON categories (label)',
    );
    await customStatement(
      'CREATE UNIQUE INDEX IF NOT EXISTS tags_label_unique ON tags (label)',
    );
  }

  /// Makes the category and tag labels unique.
  ///
  /// The picker has to tell two categories apart, and it does so by their
  /// label — so the labels must be unique. Neither table had an index on
  /// `label`, and a category could not be created at all before this
  /// migration, so duplicates can only have come from the tag side.
  ///
  /// The de-duplication runs **before** the index is created, so the
  /// migration cannot fail on an existing install. Nothing is lost: a
  /// duplicate label's join rows are repointed at the row that is kept, and
  /// the notes that carried the duplicate category keep their category.
  Future<void> _migrateToUniqueLabels() async {
    // The categories: a note points at a category by **id**, so the notes of
    // a duplicate category are repointed at the id of the row that is kept.
    await customStatement('''
      UPDATE notes
      SET category_id = (
        SELECT kept.id FROM categories kept
        JOIN categories old ON old.id = notes.category_id
        WHERE kept.label = old.label
        ORDER BY kept.created_at ASC, kept.id ASC
        LIMIT 1
      )
      WHERE category_id IN (
        SELECT id FROM categories
        WHERE id NOT IN (
          SELECT MIN(id) FROM categories GROUP BY label
        )
      )
    ''');
    await customStatement('''
      DELETE FROM categories
      WHERE id NOT IN (
        SELECT MIN(id) FROM categories GROUP BY label
      )
    ''');

    // The tags: a note points at a tag through the join table, so the join
    // rows are repointed rather than deleted. A note that carried both
    // duplicates would end up with the same row twice, which the composite
    // primary key forbids — so the repointed rows are inserted and the
    // originals are dropped.
    await customStatement('''
      INSERT OR IGNORE INTO note_tags (note_id, tag_id)
      SELECT note_tags.note_id, (
        SELECT kept.id FROM tags kept
        WHERE kept.label = (
          SELECT old.label FROM tags old WHERE old.id = note_tags.tag_id
        )
        ORDER BY kept.created_at ASC, kept.id ASC
        LIMIT 1
      )
      FROM note_tags
      WHERE tag_id IN (
        SELECT id FROM tags
        WHERE id NOT IN (
          SELECT MIN(id) FROM tags GROUP BY label
        )
      )
    ''');
    await customStatement('''
      DELETE FROM note_tags
      WHERE tag_id IN (
        SELECT id FROM tags
        WHERE id NOT IN (
          SELECT MIN(id) FROM tags GROUP BY label
        )
      )
    ''');
    await customStatement('''
      DELETE FROM tags
      WHERE id NOT IN (
        SELECT MIN(id) FROM tags GROUP BY label
      )
    ''');

    await _createUniqueLabelIndexes();
  }
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    return driftDatabase(name: 'mindspace');
  });
}
