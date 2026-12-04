import 'dart:convert';

import 'package:drift/drift.dart';

import '../../../core/errors/mindspace_exception.dart';
import '../../sync/domain/outbox_entry.dart' as sync_domain;
import '../domain/category_writer.dart';
import '../domain/note.dart' as domain;
import '../domain/note_repository.dart';
import '../domain/uuid_v7.dart';
import 'local/app_database.dart';
import 'sync_ports.dart' as ports;

/// The notes epic's write ports onto its own tables (AD-28).
///
/// Other features depend on these ports rather than on the drift database
/// itself, so the schema has exactly one owner.
abstract interface class NoteStore {
  Future<List<NoteSummary>> recentNotes({int limit});

  Future<HomeCounts> counts();

  Future<List<NoteSummary>> search(String query, {int limit});

  Future<NoteSummary?> byId(String id);
}

/// The drift-backed implementation of [NoteStore].
///
/// Every write here performs the entity write and the outbox enqueue in one
/// transaction (AD-4). No path writes an entity without enqueueing, and no
/// path enqueues without writing.
class NotesStore
    implements
        NoteStore,
        NoteRepository,
        NoteWriter,
        CategoryWriter,
        ports.OutboxStore,
        ports.ConflictStore,
        ports.RemoteNoteApplier {
  const NotesStore(this._database);

  final AppDatabase _database;

  // ---------------------------------------------------------------- reads

  @override
  Future<List<NoteSummary>> recentNotes({int limit = 5}) async {
    final query = _database.select(_database.noteRows)
      ..where((row) => row.isArchived.equals(false))
      ..orderBy([
        (row) => OrderingTerm.desc(row.isPinned),
        (row) => OrderingTerm.desc(row.updatedAt),
      ])
      ..limit(limit);

    final rows = await query.get();
    return _toSummaries(rows);
  }

  @override
  Future<HomeCounts> counts() async {
    final all = await _countWhere((row) => row.isArchived.equals(false));
    final saved = await _countWhere((row) => row.isFavourite.equals(true));
    final captured = await _countWhere(
      (row) => row.wasCapturedByVoice.equals(true),
    );
    // A count query, not a load of every row just to take its length.
    final categoryCount = await _countCategories();

    return HomeCounts(
      all: all,
      saved: saved,
      recentlyCaptured: captured,
      categories: categoryCount,
    );
  }

  @override
  Future<List<NoteSummary>> search(String query, {int limit = 20}) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      return const [];
    }
    return list(NoteQuery(text: trimmed, limit: limit));
  }

  @override
  Future<NoteSummary?> byId(String id) async {
    final row = await (_database.select(
      _database.noteRows,
    )..where((note) => note.id.equals(id))).getSingleOrNull();

    if (row == null) {
      return null;
    }
    return (await _toSummaries([row])).first;
  }

  @override
  Future<List<NoteSummary>> list(NoteQuery query) async {
    final statement = _database.select(_database.noteRows)
      ..where((row) => _matches(row, query));

    _applySort(statement, query.sort);
    statement.limit(query.limit);

    final rows = await statement.get();
    return _toSummaries(rows);
  }

  /// The notes matching [query], read through the same local query the home
  /// screen uses (AD-3).
  Future<List<NoteSummary>> listMatching(NoteQuery query) => list(query);

  @override
  Future<domain.Note?> byIdAsNote(String id) => _readNote(id);

  @override
  Future<List<domain.Category>> categories() async {
    final rows = await (_database.select(
      _database.categories,
    )..orderBy([(row) => OrderingTerm.asc(row.label)])).get();

    return rows
        .map(
          (row) => domain.Category(
            id: row.id,
            label: row.label,
            createdAt: DateTime.parse(row.createdAt),
          ),
        )
        .toList();
  }

  @override
  Future<List<domain.Tag>> tags() async {
    // Only the tags a note carries. A row no note points at is an orphan,
    // and offering it in the picker would let a person tag a note with
    // something no other note uses.
    final query = _database.select(_database.tags).join([
      innerJoin(
        _database.noteTags,
        _database.noteTags.tagId.equalsExp(_database.tags.id),
      ),
    ])..orderBy([OrderingTerm.asc(_database.tags.label)]);

    final rows = await query.get();

    // A tag carried by several notes comes back once per note.
    final seen = <String>{};
    return rows
        .where((row) => seen.add(row.readTable(_database.tags).id))
        .map(
          (row) => domain.Tag(
            id: row.readTable(_database.tags).id,
            label: row.readTable(_database.tags).label,
            createdAt: DateTime.parse(row.readTable(_database.tags).createdAt),
          ),
        )
        .toList();
  }

  // ------------------------------------------------------ category writes
  //
  // A category row is **device-local**. The outbox is note-keyed — a
  // note's `categoryId` reference rides along on the note write and reaches
  // the cloud — but a category row's own existence, rename and deletion
  // have no note id and no remote table to land in. So no outbox entry is
  // enqueued here, and nothing claims otherwise.

  @override
  Future<domain.Category> createCategory({
    required String label,
    String? id,
  }) async {
    final trimmed = label.trim();
    if (trimmed.isEmpty) {
      throw const StorageException(operation: 'create_category');
    }
    await _assertCategoryLabelIsFree(trimmed);

    final categoryId = id ?? UuidV7.mint();
    final createdAt = _stamp(DateTime.now().toUtc());

    await _database
        .into(_database.categories)
        .insert(
          CategoriesCompanion.insert(
            id: categoryId,
            label: trimmed,
            createdAt: createdAt,
          ),
        );

    return domain.Category(
      id: categoryId,
      label: trimmed,
      createdAt: DateTime.parse(createdAt),
    );
  }

  @override
  Future<domain.Category> renameCategory(
    String id, {
    required String label,
  }) async {
    final trimmed = label.trim();
    if (trimmed.isEmpty) {
      throw const StorageException(operation: 'rename_category');
    }

    return _database.transaction(() async {
      final existing = await (_database.select(
        _database.categories,
      )..where((row) => row.id.equals(id))).getSingleOrNull();
      if (existing == null) {
        throw const StorageException(operation: 'rename_category');
      }
      await _assertCategoryLabelIsFree(trimmed, exceptId: id);

      await (_database.update(_database.categories)
            ..where((row) => row.id.equals(id)))
          .write(CategoriesCompanion(label: Value(trimmed)));

      return domain.Category(
        id: id,
        label: trimmed,
        createdAt: DateTime.parse(existing.createdAt),
      );
    });
  }

  @override
  Future<void> deleteCategory(String id) async {
    await _database.transaction(() async {
      final existing = await (_database.select(
        _database.categories,
      )..where((row) => row.id.equals(id))).getSingleOrNull();
      if (existing == null) {
        throw const StorageException(operation: 'delete_category');
      }

      // The schema declares no foreign keys, so a deleted category would
      // leave its notes pointing at a dead id and their label would resolve
      // to nothing. The person is told how many notes use it and moves them
      // first.
      final users = await _countWhere((row) => row.categoryId.equals(id));
      if (users > 0) {
        throw const StorageException(operation: 'delete_category_in_use');
      }

      await (_database.delete(
        _database.categories,
      )..where((row) => row.id.equals(id))).go();
    });
  }

  @override
  Future<domain.Tag> createTag({required String label, String? id}) async {
    final trimmed = label.trim();
    if (trimmed.isEmpty) {
      throw const StorageException(operation: 'create_tag');
    }
    await _assertTagLabelIsFree(trimmed);

    final tagId = id ?? UuidV7.mint();
    final createdAt = _stamp(DateTime.now().toUtc());

    await _database
        .into(_database.tags)
        .insert(
          TagsCompanion.insert(id: tagId, label: trimmed, createdAt: createdAt),
        );

    return domain.Tag(
      id: tagId,
      label: trimmed,
      createdAt: DateTime.parse(createdAt),
    );
  }

  /// Refuses a category label that is already taken.
  ///
  /// The labels are unique, so the picker can tell two categories apart.
  /// The unique index enforces it too; this check turns the violation into
  /// a typed error rather than a database exception (AD-18).
  Future<void> _assertCategoryLabelIsFree(
    String label, {
    String? exceptId,
  }) async {
    final clash = await (_database.select(
      _database.categories,
    )..where((row) => row.label.equals(label))).get();

    if (clash.any((row) => exceptId == null || row.id != exceptId)) {
      throw const StorageException(operation: 'duplicate_label');
    }
  }

  /// Refuses a tag label that is already taken.
  Future<void> _assertTagLabelIsFree(String label) async {
    final clash = await (_database.select(
      _database.tags,
    )..where((row) => row.label.equals(label))).get();

    if (clash.isNotEmpty) {
      throw const StorageException(operation: 'duplicate_label');
    }
  }

  // --------------------------------------------------------------- writes

  @override
  Future<domain.Note> create({
    required String title,
    required String body,
    String? id,
    String? categoryId,
    List<String> tagLabels = const [],
    bool wasCapturedByVoice = false,
  }) async {
    final noteId = id ?? '';
    if (noteId.isEmpty) {
      throw const StorageException(operation: 'create');
    }

    final now = DateTime.now().toUtc();
    final createdAt = _stamp(now);
    final updatedAt = createdAt;

    return _database.transaction(() async {
      await _database
          .into(_database.noteRows)
          .insert(
            NoteRowsCompanion.insert(
              id: noteId,
              title: Value(title),
              body: Value(body),
              categoryId: Value(categoryId),
              createdAt: createdAt,
              updatedAt: updatedAt,
              isFavourite: const Value(false),
              isPinned: const Value(false),
              isArchived: const Value(false),
              wasCapturedByVoice: Value(wasCapturedByVoice),
            ),
          );

      await _writeTags(noteId, tagLabels);
      await _enqueue(noteId, 'upsert', {
        'title': title,
        'body': body,
        'categoryId': categoryId,
        'tagLabels': tagLabels,
        'wasCapturedByVoice': wasCapturedByVoice,
        'updatedAt': updatedAt,
      });

      final note = await _readNote(noteId);
      if (note == null) {
        throw const StorageException(operation: 'create');
      }
      return note;
    });
  }

  @override
  Future<domain.Note> update(
    String id, {
    String? title,
    String? body,
    String? categoryId,
    bool clearCategory = false,
    List<String>? tagLabels,
  }) async {
    final existing = await _readNote(id);
    if (existing == null) {
      throw const StorageException(operation: 'update');
    }

    final nextTitle = title ?? existing.title;
    final nextBody = body ?? existing.body;
    final nextCategoryId = clearCategory
        ? null
        : (categoryId ?? existing.categoryId);
    final nextTags = tagLabels ?? existing.tagLabels;
    final updatedAt = _stamp(DateTime.now().toUtc());

    return _database.transaction(() async {
      await (_database.update(
        _database.noteRows,
      )..where((row) => row.id.equals(id))).write(
        NoteRowsCompanion(
          title: Value(nextTitle),
          body: Value(nextBody),
          categoryId: Value(nextCategoryId),
          updatedAt: Value(updatedAt),
        ),
      );

      if (tagLabels != null) {
        await _writeTags(id, nextTags);
      }

      await _enqueue(id, 'upsert', {
        'title': nextTitle,
        'body': nextBody,
        'categoryId': nextCategoryId,
        'tagLabels': nextTags,
        'wasCapturedByVoice': existing.wasCapturedByVoice,
        'updatedAt': updatedAt,
      });

      final note = await _readNote(id);
      if (note == null) {
        throw const StorageException(operation: 'update');
      }
      return note;
    });
  }

  @override
  Future<void> delete(String id) async {
    final existing = await _readNote(id);
    if (existing == null) {
      throw const StorageException(operation: 'delete');
    }

    final deletedAt = _stamp(DateTime.now().toUtc());

    await _database.transaction(() async {
      await (_database.delete(
        _database.noteRows,
      )..where((row) => row.id.equals(id))).go();
      await (_database.delete(
        _database.noteTags,
      )..where((row) => row.noteId.equals(id))).go();

      // The tombstone is what propagates the deletion; the note row is gone
      // locally (AD-4).
      await _enqueue(id, 'delete', {
        'deletedAt': deletedAt,
        'updatedAt': deletedAt,
      });
    });
  }

  @override
  Future<domain.Note> setFavourite(String id, bool isFavourite) =>
      _setFlag(id, isFavourite, _NoteFlag.favourite);

  @override
  Future<domain.Note> setPinned(String id, bool isPinned) =>
      _setFlag(id, isPinned, _NoteFlag.pinned);

  @override
  Future<domain.Note> setArchived(String id, bool isArchived) =>
      _setFlag(id, isArchived, _NoteFlag.archived);

  Future<domain.Note> _setFlag(String id, bool value, _NoteFlag flag) async {
    final existing = await _readNote(id);
    if (existing == null) {
      throw const StorageException(operation: 'setFlag');
    }

    final updatedAt = _stamp(DateTime.now().toUtc());

    return _database.transaction(() async {
      await (_database.update(
        _database.noteRows,
      )..where((row) => row.id.equals(id))).write(
        NoteRowsCompanion(
          isFavourite: flag == _NoteFlag.favourite
              ? Value(value)
              : const Value.absent(),
          isPinned: flag == _NoteFlag.pinned
              ? Value(value)
              : const Value.absent(),
          isArchived: flag == _NoteFlag.archived
              ? Value(value)
              : const Value.absent(),
          updatedAt: Value(updatedAt),
        ),
      );

      await _enqueue(id, 'upsert', {
        'title': existing.title,
        'body': existing.body,
        'categoryId': existing.categoryId,
        'tagLabels': existing.tagLabels,
        'wasCapturedByVoice': existing.wasCapturedByVoice,
        'updatedAt': updatedAt,
      });

      final note = await _readNote(id);
      if (note == null) {
        throw const StorageException(operation: 'setFlag');
      }
      return note;
    });
  }

  /// Replaces a note's tag rows and creates any tag the store has not seen.
  /// Replaces a note's tag rows and creates any tag the store has not seen.
  ///
  /// The tag's id is a device-generated UUIDv7, not a slug. A slug collides
  /// on case — 'Work' and 'work' would share an id — and collapses every
  /// non-Latin label to the same empty id, so '工作' and 'work' would be one
  /// row and the second would be silently dropped.
  ///
  /// A label that is already known reuses that row's id, so the picker and
  /// the note always agree on which tag a label means.
  Future<void> _writeTags(String noteId, List<String> tagLabels) async {
    await (_database.delete(
      _database.noteTags,
    )..where((row) => row.noteId.equals(noteId))).go();

    for (final label in tagLabels) {
      final trimmed = label.trim();
      if (trimmed.isEmpty) {
        continue;
      }

      final existing = await (_database.select(
        _database.tags,
      )..where((row) => row.label.equals(trimmed))).getSingleOrNull();

      final tagId = existing?.id ?? UuidV7.mint();
      if (existing == null) {
        await _database
            .into(_database.tags)
            .insert(
              TagsCompanion.insert(
                id: tagId,
                label: trimmed,
                createdAt: _stamp(DateTime.now().toUtc()),
              ),
              mode: InsertMode.insertOrIgnore,
            );
      }

      await _database
          .into(_database.noteTags)
          .insert(
            NoteTagsCompanion.insert(noteId: noteId, tagId: tagId),
            mode: InsertMode.insertOrIgnore,
          );
    }

    await _pruneOrphanTags();
  }

  /// Removes the tag rows no note carries any more.
  ///
  /// Without this, removing a tag from a note would leave its row behind
  /// forever and the picker would keep offering a tag that no note has.
  Future<void> _pruneOrphanTags() async {
    await _database.customStatement('''
      DELETE FROM tags
      WHERE id NOT IN (SELECT DISTINCT tag_id FROM note_tags)
    ''');
  }

  /// Enqueues an outbox entry. Called only from inside the write
  /// transaction, so the entry and the write land together (AD-4).
  Future<void> _enqueue(
    String noteId,
    String operation,
    Map<String, Object?> payload,
  ) async {
    await _database
        .into(_database.outboxEntries)
        .insert(
          OutboxEntriesCompanion.insert(
            id: UuidV7.mint(),
            noteId: noteId,
            operation: operation,
            payload: jsonEncode(payload),
            state: const Value('pending'),
            enqueuedAt: _stamp(DateTime.now().toUtc()),
          ),
        );
  }

  // ------------------------------------------------------- outbox port

  /// Claims the oldest pending entry (AD-26).
  ///
  /// The claim is one atomic conditional update — `UPDATE ... WHERE id = ?
  /// AND state = 'pending'` — executed inside the same transaction that reads
  /// the payload, so a drain never writes an entry it did not claim and two
  /// drains never claim the same one.
  @override
  Future<sync_domain.OutboxEntry?> claimNext({
    required String drainId,
    required DateTime now,
    DateTime? leaseExpiredBefore,
    Set<String> excludeIds = const {},
  }) {
    return _database.transaction(() async {
      final leaseCutoff = _stamp(leaseExpiredBefore ?? now);
      final query = _database.select(_database.outboxEntries)
        ..where(
          (row) =>
              (row.state.equals('pending') |
                  (row.state.equals('claimed') &
                      row.claimedAt.isNotNull() &
                      row.claimedAt.isSmallerThanValue(leaseCutoff))) &
              row.id.isNotIn(excludeIds),
        )
        ..orderBy([(row) => OrderingTerm.asc(row.enqueuedAt)])
        ..limit(1);

      final candidates = await query.get();

      if (candidates.isEmpty) {
        return null;
      }

      final candidate = candidates.first;
      final affected =
          await (_database.update(_database.outboxEntries)..where(
                (row) =>
                    row.id.equals(candidate.id) & row.state.equals('pending'),
              ))
              .write(
                OutboxEntriesCompanion(
                  state: const Value('claimed'),
                  claimedAt: Value(_stamp(now)),
                  claimedBy: Value(drainId),
                ),
              );

      if (affected != 1) {
        // Another drain took it between the read and the update. It is not
        // claimed, so this drain moves on to the next entry (AD-26).
        return null;
      }

      return _toOutboxEntry(
        candidate.copyWith(
          state: 'claimed',
          claimedAt: Value(_stamp(now)),
          claimedBy: Value(drainId),
        ),
      );
    });
  }

  @override
  Future<void> markDone(String entryId) async {
    await (_database.update(
      _database.outboxEntries,
    )..where((row) => row.id.equals(entryId))).write(
      OutboxEntriesCompanion(
        state: const Value('done'),
        claimedAt: const Value<String?>(null),
        claimedBy: const Value<String?>(null),
      ),
    );
  }

  @override
  Future<void> release(String entryId, {String? reason}) async {
    await (_database.update(
      _database.outboxEntries,
    )..where((row) => row.id.equals(entryId))).write(
      OutboxEntriesCompanion(
        state: const Value('pending'),
        claimedAt: const Value<String?>(null),
        claimedBy: const Value<String?>(null),
      ),
    );
  }

  @override
  Future<List<sync_domain.OutboxEntry>> pending() async {
    final rows =
        await (_database.select(_database.outboxEntries)
              ..where((row) => row.state.equals('pending'))
              ..orderBy([(row) => OrderingTerm.asc(row.enqueuedAt)]))
            .get();
    return rows.map(_toOutboxEntry).toList();
  }

  @override
  Future<bool> hasPendingTombstone(String noteId) async {
    final row =
        await (_database.select(_database.outboxEntries)..where(
              (row) =>
                  row.noteId.equals(noteId) &
                  row.operation.equals('delete') &
                  row.state.equals('pending'),
            ))
            .getSingleOrNull();
    return row != null;
  }

  @override
  Future<bool> wasTombstoneDrained(String noteId) async {
    // The tombstone entry itself becomes `done` when it drains, so its
    // presence in that state is the record that the deletion reached the
    // cloud (AD-27).
    final row =
        await (_database.select(_database.outboxEntries)..where(
              (row) =>
                  row.noteId.equals(noteId) &
                  row.operation.equals('delete') &
                  row.state.equals('done'),
            ))
            .get();
    return row.isNotEmpty;
  }

  @override
  Future<int> pendingCount() => _countOutbox('pending');

  @override
  Future<int> claimedCount() => _countOutbox('claimed');

  @override
  Future<int> failedCount() => _countOutbox('failed');

  // ----------------------------------------------------- conflict port

  @override
  Future<void> record(sync_domain.NoteConflict conflict) async {
    await _database
        .into(_database.conflicts)
        .insert(
          ConflictsCompanion.insert(
            id: conflict.id,
            noteId: conflict.noteId,
            survivingVersion: conflict.survivingVersion,
            conflictingVersion: conflict.conflictingVersion,
            resolutionKind: conflict.resolutionKind,
            detectedAt: _stamp(conflict.detectedAt),
            resolvedAt: Value(
              conflict.resolvedAt == null ? null : _stamp(conflict.resolvedAt!),
            ),
          ),
          mode: InsertMode.insertOrIgnore,
        );
  }

  @override
  Future<List<sync_domain.NoteConflict>> forNote(String noteId) async {
    final rows =
        await (_database.select(_database.conflicts)
              ..where((row) => row.noteId.equals(noteId))
              ..orderBy([(row) => OrderingTerm.desc(row.detectedAt)]))
            .get();

    return rows.map(_toConflict).toList();
  }

  @override
  Future<int> unresolvedCount() async {
    final count = _database.conflicts.id.count();
    final query = _database.selectOnly(_database.conflicts)
      ..addColumns([count])
      ..where(_database.conflicts.resolvedAt.isNull());
    final row = await query.getSingle();
    return row.read(count) ?? 0;
  }

  // -------------------------------------------------- remote apply port

  @override
  Future<DateTime?> lastSeenRemoteUpdatedAt(String noteId) async {
    final row = await (_database.select(
      _database.noteSyncStates,
    )..where((state) => state.noteId.equals(noteId))).getSingleOrNull();
    return row == null ? null : DateTime.parse(row.lastSeenRemoteUpdatedAt);
  }

  @override
  Future<domain.Note?> localNote(String noteId) => _readNote(noteId);

  @override
  Future<void> applySurvivor(sync_domain.RemoteNote remote) async {
    await _database.transaction(() async {
      final existing = await (_database.select(
        _database.noteRows,
      )..where((row) => row.id.equals(remote.id))).getSingleOrNull();

      if (existing == null) {
        await _database
            .into(_database.noteRows)
            .insert(
              NoteRowsCompanion.insert(
                id: remote.id,
                title: Value(remote.title),
                body: Value(remote.body),
                categoryId: Value(remote.categoryId),
                createdAt: _stamp(remote.updatedAt),
                updatedAt: _stamp(remote.updatedAt),
                isFavourite: Value(remote.isFavourite),
                isPinned: Value(remote.isPinned),
                isArchived: Value(remote.isArchived),
                wasCapturedByVoice: Value(remote.wasCapturedByVoice),
              ),
            );
      } else {
        await (_database.update(
          _database.noteRows,
        )..where((row) => row.id.equals(remote.id))).write(
          NoteRowsCompanion(
            title: Value(remote.title),
            body: Value(remote.body),
            categoryId: Value(remote.categoryId),
            updatedAt: Value(_stamp(remote.updatedAt)),
            isFavourite: Value(remote.isFavourite),
            isPinned: Value(remote.isPinned),
            isArchived: Value(remote.isArchived),
          ),
        );
      }

      await _writeTags(remote.id, remote.tagLabels);
      await recordLastSeenRemoteUpdatedAt(remote.id, remote.updatedAt);
    });
  }

  @override
  Future<void> recordLastSeenRemoteUpdatedAt(
    String noteId,
    DateTime updatedAt,
  ) async {
    await _database
        .into(_database.noteSyncStates)
        .insertOnConflictUpdate(
          NoteSyncStatesCompanion.insert(
            noteId: noteId,
            lastSeenRemoteUpdatedAt: _stamp(updatedAt),
            lastSyncedAt: Value(_stamp(DateTime.now().toUtc())),
          ),
        );
  }

  // -------------------------------------------------------------- helpers

  sync_domain.OutboxEntry _toOutboxEntry(OutboxEntry row) {
    return sync_domain.OutboxEntry(
      id: row.id,
      noteId: row.noteId,
      operation: row.operation,
      payload: row.payload,
      state: row.state,
      enqueuedAt: DateTime.parse(row.enqueuedAt),
      claimedAt: row.claimedAt == null ? null : DateTime.parse(row.claimedAt!),
      claimedBy: row.claimedBy,
    );
  }

  sync_domain.NoteConflict _toConflict(Conflict row) {
    return sync_domain.NoteConflict(
      id: row.id,
      noteId: row.noteId,
      survivingVersion: row.survivingVersion,
      conflictingVersion: row.conflictingVersion,
      resolutionKind: row.resolutionKind,
      detectedAt: DateTime.parse(row.detectedAt),
      resolvedAt: row.resolvedAt == null
          ? null
          : DateTime.parse(row.resolvedAt!),
    );
  }

  Future<int> _countOutbox(String state) async {
    final count = _database.outboxEntries.id.count();
    final query = _database.selectOnly(_database.outboxEntries)
      ..addColumns([count])
      ..where(_database.outboxEntries.state.equals(state));
    final row = await query.getSingle();
    return row.read(count) ?? 0;
  }

  Future<domain.Note?> _readNote(String id) async {
    final row = await (_database.select(
      _database.noteRows,
    )..where((note) => note.id.equals(id))).getSingleOrNull();

    if (row == null) {
      return null;
    }

    final categoryLabel = row.categoryId == null
        ? null
        : await _categoryLabel(row.categoryId!);
    final tagLabels = await _tagLabelsFor(row.id);

    return domain.Note(
      id: row.id,
      title: row.title.isEmpty ? 'Untitled note' : row.title,
      body: row.body,
      categoryId: row.categoryId,
      categoryLabel: categoryLabel,
      tagLabels: tagLabels,
      isFavourite: row.isFavourite,
      isPinned: row.isPinned,
      isArchived: row.isArchived,
      wasCapturedByVoice: row.wasCapturedByVoice,
      createdAt: DateTime.parse(row.createdAt),
      updatedAt: DateTime.parse(row.updatedAt),
    );
  }

  Future<String?> _categoryLabel(String categoryId) async {
    final row = await (_database.select(
      _database.categories,
    )..where((c) => c.id.equals(categoryId))).getSingleOrNull();
    return row?.label;
  }

  Future<List<String>> _tagLabelsFor(String noteId) async {
    final noteTagRows = await (_database.select(
      _database.noteTags,
    )..where((row) => row.noteId.equals(noteId))).get();

    if (noteTagRows.isEmpty) {
      return const [];
    }

    final tagIds = noteTagRows.map((row) => row.tagId).toList();
    final tagRows = await (_database.select(
      _database.tags,
    )..where((row) => row.id.isIn(tagIds))).get();

    final labelById = {for (final tag in tagRows) tag.id: tag.label};
    return noteTagRows
        .map((row) => labelById[row.tagId])
        .whereType<String>()
        .toList();
  }

  /// Builds the SQL predicate for [query].
  ///
  /// The keyword match is a LIKE over the title and the body — the search
  /// mechanism is LIKE, not FTS5, and the body is plain text.
  Expression<bool> _matches(NoteRows row, NoteQuery query) {
    Expression<bool> predicate = const Constant(true);

    final text = query.text.trim();
    if (text.isNotEmpty) {
      final pattern = '%${_escapeLike(text)}%';
      predicate =
          predicate & (row.title.like(pattern) | row.body.like(pattern));
    }

    if (query.categoryId != null) {
      predicate = predicate & row.categoryId.equals(query.categoryId!);
    }
    for (final tagId in query.tagIds) {
      // A note must carry **every** tag the query names. The join table's
      // composite primary key `(note_id, tag_id)` makes each subquery
      // indexed.
      final carriesTag = existsQuery(
        _database.select(_database.noteTags)..where(
          (join) => join.noteId.equalsExp(row.id) & join.tagId.equals(tagId),
        ),
      );
      predicate = predicate & carriesTag;
    }
    if (query.isFavourite) {
      predicate = predicate & row.isFavourite.equals(true);
    }
    if (query.isPinned) {
      predicate = predicate & row.isPinned.equals(true);
    }
    if (query.isArchived) {
      predicate = predicate & row.isArchived.equals(true);
    }
    if (query.wasCapturedByVoice) {
      predicate = predicate & row.wasCapturedByVoice.equals(true);
    }

    return predicate;
  }

  void _applySort(
    SimpleSelectStatement<$NoteRowsTable, NoteRow> statement,
    NoteSort sort,
  ) {
    switch (sort) {
      case NoteSort.updatedDescending:
        statement.orderBy([
          (row) => OrderingTerm.desc(row.isPinned),
          (row) => OrderingTerm.desc(row.updatedAt),
        ]);
      case NoteSort.updatedAscending:
        statement.orderBy([(row) => OrderingTerm.asc(row.updatedAt)]);
      case NoteSort.titleAscending:
        statement.orderBy([(row) => OrderingTerm.asc(row.title)]);
      case NoteSort.createdDescending:
        statement.orderBy([(row) => OrderingTerm.desc(row.createdAt)]);
    }
  }

  Future<int> _countWhere(
    Expression<bool> Function($NoteRowsTable predicate) predicate,
  ) async {
    final count = _database.noteRows.id.count();
    final query = _database.selectOnly(_database.noteRows)
      ..addColumns([count])
      ..where(predicate(_database.noteRows));
    final row = await query.getSingle();
    return row.read(count) ?? 0;
  }

  /// How many categories exist.
  Future<int> _countCategories() async {
    final count = _database.categories.id.count();
    final query = _database.selectOnly(_database.categories)
      ..addColumns([count]);
    final row = await query.getSingle();
    return row.read(count) ?? 0;
  }

  Future<List<NoteSummary>> _toSummaries(List<NoteRow> rows) async {
    if (rows.isEmpty) {
      return const [];
    }

    final categories = await _database.select(_database.categories).get();
    final categoryById = {for (final c in categories) c.id: c.label};

    final noteIds = rows.map((row) => row.id).toList();
    final noteTagRows = await (_database.select(
      _database.noteTags,
    )..where((row) => row.noteId.isIn(noteIds))).get();
    final tagIds = noteTagRows.map((row) => row.tagId).toList();
    final tags = tagIds.isEmpty
        ? const <Tag>[]
        : await (_database.select(
            _database.tags,
          )..where((row) => row.id.isIn(tagIds))).get();
    final tagById = {for (final tag in tags) tag.id: tag.label};

    final tagsByNote = <String, List<String>>{};
    for (final noteTag in noteTagRows) {
      final label = tagById[noteTag.tagId];
      if (label == null) {
        continue;
      }
      tagsByNote.putIfAbsent(noteTag.noteId, () => <String>[]).add(label);
    }

    return rows.map((row) {
      return NoteSummary(
        id: row.id,
        title: row.title.isEmpty ? 'Untitled note' : row.title,
        preview: _previewOf(row.body),
        modifiedAt: DateTime.parse(row.updatedAt).toLocal(),
        categoryId: row.categoryId,
        categoryLabel: row.categoryId == null
            ? null
            : categoryById[row.categoryId],
        tagLabels: tagsByNote[row.id] ?? const [],
        isPinned: row.isPinned,
        isFavourite: row.isFavourite,
        isArchived: row.isArchived,
      );
    }).toList();
  }

  String _previewOf(String body) {
    final flattened = body.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (flattened.length <= 140) {
      return flattened;
    }
    return '${flattened.substring(0, 140)}…';
  }

  String _escapeLike(String value) {
    return value.replaceAll('%', r'\%').replaceAll('_', r'\_');
  }

  String _stamp(DateTime value) => value.toUtc().toIso8601String();
}

/// The flag a single-flag write changes.
enum _NoteFlag { favourite, pinned, archived }
