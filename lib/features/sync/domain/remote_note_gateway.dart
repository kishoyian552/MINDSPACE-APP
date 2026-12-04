import 'outbox_entry.dart';

/// The sync epic's port onto the remote note mirror.
///
/// The remote table and its RLS policies belong to the cloud epic (AD-5,
/// AD-16); the sync epic writes here and holds no remote schema of its own.
abstract interface class RemoteNoteGateway {
  /// Writes one note to the cloud, idempotently.
  ///
  /// The write is keyed on [entryId], so a retried drain cannot duplicate
  /// its effect (AD-10). The note's own id is the device-generated UUIDv7 and
  /// is sent verbatim — the server never mints a competing one (AD-11,
  /// AD-30).
  Future<void> upsertNote({
    required String entryId,
    required String noteId,
    required Map<String, Object?> fields,
  });

  /// Deletes one note from the cloud, idempotently.
  ///
  /// Keyed on [entryId] for the same reason as [upsertNote] (AD-10).
  Future<void> deleteNote({
    required String entryId,
    required String noteId,
    required DateTime deletedAt,
  });

  /// The remote notes changed since [since], or every remote note when
  /// [since] is null.
  ///
  /// The rows carry their server-stamped `updatedAt`, so the device compares
  /// two server clocks rather than its own (AD-9).
  Future<List<RemoteNote>> changedSince(DateTime? since);

  /// The ids of the remote notes the user owns.
  ///
  /// Used on sign-in to enumerate the user's notes by id and import each
  /// under its original id, so a restore repopulates the same id space the
  /// device used before (AD-11).
  Future<List<String>> remoteNoteIds();
}

/// The sync epic's port onto the connectivity signal.
///
/// `connectivity_plus` supplies the signal; it never gates a read — every
/// read resolves from the local database (AD-3, AD-10).
abstract interface class ConnectivitySignal {
  /// Whether the device currently has a network path.
  Future<bool> isOnline();

  /// Emits whenever the connectivity state changes.
  Stream<bool> onChanged();
}
