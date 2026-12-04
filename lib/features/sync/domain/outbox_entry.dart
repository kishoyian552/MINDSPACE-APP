/// The sync epic's domain.
///
/// Pure Dart — it imports no Flutter and no data-layer package (AD-2).
library;

/// A queued local write, waiting to reach the cloud (AD-4).
///
/// The shape is owned by the sync epic but shaped by the notes epic, because
/// the outbox table is notes-owned (AD-5). The notes epic's `OutboxStore`
/// port hands these out; the drain never reads the table directly (AD-28).
class OutboxEntry {
  const OutboxEntry({
    required this.id,
    required this.noteId,
    required this.operation,
    required this.payload,
    required this.state,
    required this.enqueuedAt,
    this.claimedAt,
    this.claimedBy,
  });

  /// The id of this queue entry. The remote write is keyed on it, so a
  /// retried drain cannot duplicate its effect (AD-10).
  final String id;

  /// The note this entry writes.
  final String noteId;

  /// `upsert` for a create, an edit or a flag change; `delete` for a
  /// tombstone (AD-4).
  final String operation;

  /// The write's fields, as JSON.
  final String payload;

  /// `pending`, `claimed` or `done`.
  final String state;

  /// When the entry was queued.
  final DateTime enqueuedAt;

  /// When a drain claimed it, if one has.
  final DateTime? claimedAt;

  /// The id of the drain that claimed it. A drain that dies mid-claim leaves
  /// the entry claimable again after a lease timeout (AD-26).
  final String? claimedBy;

  /// Whether this entry is a tombstone.
  bool get isTombstone => operation == 'delete';
}

/// A conflict between two versions of a note, both of which are kept (AD-9).
class NoteConflict {
  const NoteConflict({
    required this.id,
    required this.noteId,
    required this.survivingVersion,
    required this.conflictingVersion,
    required this.resolutionKind,
    required this.detectedAt,
    this.resolvedAt,
  });

  final String id;
  final String noteId;

  /// The version that won, as JSON.
  final String survivingVersion;

  /// The version that was kept for review, as JSON.
  final String conflictingVersion;

  /// `content` when two edits diverged, `delete_vs_update` when a delete met
  /// an update (AD-27).
  final String resolutionKind;

  final DateTime detectedAt;

  /// When the user dealt with the conflict, if they have.
  final DateTime? resolvedAt;

  /// Whether the conflict is still awaiting the user's attention.
  bool get isUnresolved => resolvedAt == null;
}

/// How a conflict was resolved.
enum ConflictResolution {
  /// Two edits diverged; the newer server-stamped version won.
  content('content'),

  /// A delete met an update; the tombstone won, so the note stays deleted
  /// (AD-27).
  deleteVersusUpdate('delete_vs_update');

  const ConflictResolution(this.kind);

  /// The value stored in the `resolution_kind` column.
  final String kind;
}

/// A remote note row, as the cloud holds it.
///
/// The id is the device-generated UUIDv7 and is stored verbatim (AD-11). The
/// remote `updatedAt` is stamped by the database server, never by the device
/// clock, so conflict detection compares two server-stamped values (AD-9).
class RemoteNote {
  const RemoteNote({
    required this.id,
    required this.title,
    required this.body,
    required this.updatedAt,
    this.categoryId,
    this.tagLabels = const [],
    this.isFavourite = false,
    this.isPinned = false,
    this.isArchived = false,
    this.wasCapturedByVoice = false,
  });

  final String id;
  final String title;
  final String body;
  final String? categoryId;
  final List<String> tagLabels;
  final bool isFavourite;
  final bool isPinned;
  final bool isArchived;
  final bool wasCapturedByVoice;

  /// The server-stamped timestamp of the remote row.
  final DateTime updatedAt;

  /// Whether this remote row carries the same content as [other].
  ///
  /// The comparison is on the content fields only — the timestamps are
  /// compared separately, because a conflict needs *both* a later remote
  /// timestamp and different content (AD-9).
  bool hasSameContentAs(RemoteNote other) {
    return title == other.title &&
        body == other.body &&
        categoryId == other.categoryId &&
        isFavourite == other.isFavourite &&
        isPinned == other.isPinned &&
        isArchived == other.isArchived &&
        _sameLabels(tagLabels, other.tagLabels);
  }

  static bool _sameLabels(List<String> a, List<String> b) {
    if (a.length != b.length) {
      return false;
    }
    final left = [...a]..sort();
    final right = [...b]..sort();
    for (var index = 0; index < left.length; index++) {
      if (left[index] != right[index]) {
        return false;
      }
    }
    return true;
  }
}
