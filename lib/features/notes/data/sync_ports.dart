import '../../sync/domain/outbox_entry.dart';
import '../domain/note.dart' as domain;

/// The notes epic's write ports onto the outbox, the conflicts table and the
/// remote-apply path (AD-28).
///
/// Other features depend on these ports rather than on the drift database
/// itself, so the schema has exactly one owner. The sync epic's drain and
/// conflict resolver hold no drift reference to a notes-owned table.
abstract interface class OutboxStore {
  /// Claims the oldest pending entry and returns it, or null when there is
  /// nothing to claim.
  ///
  /// The claim is one atomic conditional update — it affects exactly one row
  /// or the entry is not claimed (AD-26).
  ///
  /// The entries whose ids are in [excludeIds] are skipped, so a drain that
  /// has already attempted an entry does not claim it again in the same run.
  Future<OutboxEntry?> claimNext({
    required String drainId,
    required DateTime now,
    DateTime? leaseExpiredBefore,
    Set<String> excludeIds = const {},
  });

  /// Marks an entry done. The entry id is the key, so a second call is a
  /// no-op rather than a duplicate (AD-10).
  Future<void> markDone(String entryId);

  /// Returns a claimed entry to the queue, so a failed drain retries it
  /// without duplicating its effect (AD-10).
  Future<void> release(String entryId, {String? reason});

  /// The entries still waiting, oldest first.
  Future<List<OutboxEntry>> pending();

  /// Whether a pending tombstone exists for [noteId] (AD-27).
  Future<bool> hasPendingTombstone(String noteId);

  /// Whether the note id was tombstoned and the tombstone already drained
  /// (AD-27).
  Future<bool> wasTombstoneDrained(String noteId);

  /// The number of entries still waiting to drain.
  Future<int> pendingCount();

  /// The number of entries a drain is currently working on.
  Future<int> claimedCount();

  /// The number of entries whose last drain attempt failed.
  Future<int> failedCount();
}

/// The notes epic's write port onto the conflicts table (AD-28).
abstract interface class ConflictStore {
  /// Records a conflict, keeping both versions (AD-9).
  Future<void> record(NoteConflict conflict);

  /// The conflicts recorded for [noteId], newest first.
  Future<List<NoteConflict>> forNote(String noteId);

  /// The number of unresolved conflicts across every note.
  Future<int> unresolvedCount();
}

/// The notes epic's port for applying a remote row into the local store
/// (AD-28, AD-3).
///
/// The network only ever writes *into* the local database, through the outbox
/// drain. This port is where that write happens.
abstract interface class RemoteNoteApplier {
  /// The last remote timestamp the device reconciled for [noteId], or null
  /// when the device has never seen it (AD-9).
  Future<DateTime?> lastSeenRemoteUpdatedAt(String noteId);

  /// The local note with [noteId], or null when there is none.
  Future<domain.Note?> localNote(String noteId);

  /// Applies [remote] to the local store as the surviving version.
  ///
  /// This is the survivor write of a resolution, not a user edit, so it does
  /// not enqueue an outbox entry — the remote row is already the cloud's
  /// state.
  Future<void> applySurvivor(RemoteNote remote);

  /// Records the remote timestamp the device has now reconciled for
  /// [noteId] (AD-9).
  Future<void> recordLastSeenRemoteUpdatedAt(String noteId, DateTime updatedAt);
}
