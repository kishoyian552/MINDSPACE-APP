import '../../home/domain/home_repository.dart';
import '../../notes/data/sync_ports.dart';
import '../domain/outbox_entry.dart';

/// The sync epic's read port onto the outbox and the conflicts table
/// (AD-28).
///
/// The sync epic holds no drift references to notes-owned tables — it reads
/// the queue through this port.
abstract interface class OutboxStateReader {
  /// The real state of the queue, read from the outbox (AD-3).
  Future<SyncState> readState();

  /// The number of conflicts awaiting the user's attention (AD-9).
  Future<int> conflictCount();

  /// The conflicts recorded for [noteId], so the note detail can show the
  /// retained version for review (AD-9).
  Future<List<NoteConflict>> conflictsFor(String noteId);
}

/// The drift-backed implementation of [OutboxStateReader].
class OutboxStateReaderImpl implements OutboxStateReader {
  const OutboxStateReaderImpl(this._outbox, this._conflicts);

  final OutboxStore _outbox;
  final ConflictStore _conflicts;

  @override
  Future<SyncState> readState() async {
    // The state is read from the actual queue, never from a placeholder
    // (AD-3).
    final pending = await _outbox.pendingCount();
    final claimed = await _outbox.claimedCount();
    final failed = await _outbox.failedCount();

    if (failed > 0) {
      return SyncState.failed;
    }
    if (claimed > 0) {
      return SyncState.syncing;
    }
    if (pending > 0) {
      return SyncState.pending;
    }
    return SyncState.upToDate;
  }

  @override
  Future<int> conflictCount() => _conflicts.unresolvedCount();

  @override
  Future<List<NoteConflict>> conflictsFor(String noteId) {
    return _conflicts.forNote(noteId);
  }
}
