import '../../notes/data/notes_store.dart';
import '../../sync/data/sync_state_port.dart';
import '../../sync/domain/remote_note_gateway.dart';
import '../domain/home_repository.dart';

/// The data-layer implementation of the home screen's reads.
///
/// It depends on the notes epic's store and the sync epic's outbox reader —
/// never on a database directly (AD-2).
class HomeRepositoryImpl implements HomeRepository {
  const HomeRepositoryImpl({
    required this.notes,
    required this.outbox,
    required this.connectivity,
  });

  final NoteStore notes;
  final OutboxStateReader outbox;
  final ConnectivitySignal connectivity;

  @override
  Future<List<NoteSummary>> recentNotes({int limit = 5}) {
    return notes.recentNotes(limit: limit);
  }

  @override
  Future<HomeCounts> counts() {
    return notes.counts();
  }

  @override
  Future<SyncState> syncState() async {
    // The queue state is read from the actual outbox, never from a
    // placeholder (AD-3).
    final state = await outbox.readState();

    // An offline device with work still queued reads as offline rather than
    // pending — the two are different things to the person looking at it.
    if (state == SyncState.pending || state == SyncState.upToDate) {
      if (!await connectivity.isOnline()) {
        return SyncState.offline;
      }
    }

    return state;
  }

  @override
  Future<int> conflictCount() {
    return outbox.conflictCount();
  }

  @override
  Future<List<NoteSummary>> search(String query, {int limit = 20}) {
    return notes.search(query, limit: limit);
  }
}
