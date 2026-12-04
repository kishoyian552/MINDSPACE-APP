/// The domain of the home screen.
///
/// Pure Dart — it imports no Flutter and no data-layer package (AD-2). It
/// declares the interface the presentation layer depends on, and nothing
/// about how the data is stored.
///
/// The note types the home screen renders — `NoteSummary` and `HomeCounts` —
/// are owned by the notes epic, which declares the shared domain entities
/// once (spine Consistency Conventions). They are re-exported here so a
/// consumer of the home screen reads them from one place.
library;

import '../../notes/domain/note_repository.dart' show HomeCounts, NoteSummary;

export '../../notes/domain/note_repository.dart' show HomeCounts, NoteSummary;

/// The state of the synchronisation queue, read from the real outbox.
enum SyncState { upToDate, pending, offline, syncing, failed }

/// What the home screen reads.
abstract interface class HomeRepository {
  /// The most recent notes, newest first.
  Future<List<NoteSummary>> recentNotes({int limit = 5});

  /// The counts shown on the home tiles.
  Future<HomeCounts> counts();

  /// The real state of the synchronisation queue.
  Future<SyncState> syncState();

  /// The number of conflicts awaiting the user's attention (AD-9).
  Future<int> conflictCount();

  /// The notes matching a keyword. An empty query returns nothing, which the
  /// presentation layer treats as "no search running" rather than "no
  /// results" — an empty query is not the same as an empty store.
  Future<List<NoteSummary>> search(String query, {int limit = 20});
}
