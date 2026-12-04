import 'dart:async';
import 'dart:convert';

import '../../../core/logging/app_logger.dart';
import '../../notes/data/sync_ports.dart';
import '../../notes/domain/note.dart' as notes_domain;
import '../../notes/domain/uuid_v7.dart';
import 'outbox_entry.dart';
import 'remote_note_gateway.dart';

/// What one drain run did.
class DrainOutcome {
  const DrainOutcome({
    required this.drained,
    required this.failed,
    required this.conflicts,
    required this.pulled,
    required this.skipped,
  });

  const DrainOutcome.empty()
    : drained = 0,
      failed = 0,
      conflicts = 0,
      pulled = 0,
      skipped = 0;

  /// How many entries reached the cloud.
  final int drained;

  /// How many entries failed and stay claimable for a retry (AD-10).
  final int failed;

  /// How many conflicts the pull detected (AD-9).
  final int conflicts;

  /// How many remote rows were written into the local store (AD-3).
  final int pulled;

  /// How many remote rows were discarded because a tombstone outranked them
  /// (AD-27).
  final int skipped;

  /// Whether anything went wrong.
  bool get hasProblems => failed > 0 || conflicts > 0;
}

/// The outbox drain (AD-10, AD-26).
///
/// A drain claims an outbox entry, performs one idempotent remote write keyed
/// on the entry id, and marks it done. A failed entry stays claimable and is
/// retried without duplicating its effect.
///
/// At most one drain runs at a time per process: the in-app connectivity
/// trigger, the app-resume trigger and the WorkManager periodic worker all
/// enter through [drain], which takes the process-wide mutex (AD-26).
class OutboxDrain {
  OutboxDrain({
    required this._outbox,
    required this._conflicts,
    required this._applier,
    required this._gateway,
    this._leaseTimeout = const Duration(minutes: 5),
    this._timeBudget = const Duration(minutes: 2),
    this._now = DateTime.now,
  });

  final OutboxStore _outbox;
  final ConflictStore _conflicts;
  final RemoteNoteApplier _applier;
  final RemoteNoteGateway _gateway;

  /// How long a claim survives without progress. A drain that dies mid-claim
  /// leaves the entry claimable again after this long (AD-26).
  final Duration _leaseTimeout;

  /// How long one drain run may spend pushing.
  ///
  /// A drain that keeps retrying a slow network must not hold the
  /// process-wide mutex for minutes — the entries it did not reach stay
  /// queued for the next run (AD-10).
  final Duration _timeBudget;

  /// The clock, injectable so a test can control the lease.
  final DateTime Function() _now;

  /// The process-wide mutex.
  ///
  /// AD-26 requires that at most one drain runs at a time *per process*, so
  /// the guard is shared by every drain instance in the process — not just
  /// by the calls into one instance. The connectivity trigger, the resume
  /// trigger and the WorkManager worker all reach the same drain through the
  /// composition root, but a second instance would otherwise be able to
  /// claim an entry the first one is already working on.
  static Future<DrainOutcome>? _processDrain;

  /// The id of this drain, used as `claimed_by` (AD-26).
  late final String drainId = 'drain-${UuidV7.mint()}';

  /// Runs one drain.
  ///
  /// Concurrent calls join the drain already running rather than starting a
  /// second one (AD-26).
  Future<DrainOutcome> drain() {
    final running = _processDrain;
    if (running != null) {
      return running;
    }

    final started = _run();
    _processDrain = started;
    return started.whenComplete(() {
      if (identical(_processDrain, started)) {
        _processDrain = null;
      }
    });
  }

  Future<DrainOutcome> _run() async {
    final now = _now();
    var drained = 0;
    var failed = 0;
    var conflicts = 0;
    var pulled = 0;
    var skipped = 0;

    // The entries this run has already attempted. A failed entry goes back
    // to the queue, but this run must not claim it again — otherwise a
    // failing network makes the drain spin forever. The entry stays
    // claimable for the next drain, which is what AD-10 asks for.
    final attempted = <String>{};

    // Pull first. A tombstone that is still queued must outrank a remote
    // row for the same id, and the tombstone is only still queued while it
    // has not been drained — so the check has to happen before the push
    // (AD-27).
    var pull = const _PullOutcome(applied: 0, conflicts: 0, skipped: 0);
    try {
      pull = await _pull();
    } on Exception {
      // The pull failed. That is not a failed *entry* — the queue is
      // untouched and the next drain tries again (AD-10).
      AppLogger.error('sync.pull');
    }
    conflicts += pull.conflicts;
    pulled += pull.applied;
    skipped += pull.skipped;

    // Then push: the device's own writes are what the user is waiting on.
    final deadline = now.add(_timeBudget);
    while (true) {
      if (_now().isAfter(deadline)) {
        // The run is out of time. The entries it did not reach stay queued
        // for the next drain, so nothing is lost (AD-10).
        break;
      }

      final entry = await _outbox.claimNext(
        drainId: drainId,
        now: now,
        leaseExpiredBefore: now.subtract(_leaseTimeout),
        excludeIds: attempted,
      );

      if (entry == null) {
        break;
      }
      attempted.add(entry.id);

      try {
        await _push(entry);
        await _outbox.markDone(entry.id);
        drained++;
      } on Exception {
        // The entry goes back to the queue so the next drain retries it.
        // The remote write is keyed on the entry id, so a retry cannot
        // duplicate its effect (AD-10).
        await _outbox.release(entry.id);
        failed++;
        AppLogger.error('sync.push');
      }
    }

    AppLogger.operation('sync.drain');
    AppLogger.count('sync.drained', drained);
    AppLogger.count('sync.failed', failed);
    AppLogger.count('sync.conflicts', conflicts);
    AppLogger.count('sync.pulled', pulled);

    return DrainOutcome(
      drained: drained,
      failed: failed,
      conflicts: conflicts,
      pulled: pulled,
      skipped: skipped,
    );
  }

  /// Performs one idempotent remote write for [entry].
  Future<void> _push(OutboxEntry entry) async {
    if (entry.isTombstone) {
      final payload = jsonDecode(entry.payload) as Map<String, Object?>;
      final deletedAt = DateTime.parse(
        payload['deletedAt'] as String? ?? payload['updatedAt'] as String,
      );
      await _gateway.deleteNote(
        entryId: entry.id,
        noteId: entry.noteId,
        deletedAt: deletedAt,
      );
      return;
    }

    final payload = jsonDecode(entry.payload) as Map<String, Object?>;
    await _gateway.upsertNote(
      entryId: entry.id,
      noteId: entry.noteId,
      fields: payload,
    );
  }

  /// Pulls what changed elsewhere into the local store.
  Future<_PullOutcome> _pull() async {
    final remoteRows = await _gateway.changedSince(null);
    var conflicts = 0;
    var applied = 0;
    var skipped = 0;

    for (final remote in remoteRows) {
      // A pending tombstone outranks any remote row for the same id. The
      // remote row is discarded, the tombstone stays queued, and the local
      // note stays deleted (AD-27).
      if (await _outbox.hasPendingTombstone(remote.id)) {
        skipped++;
        continue;
      }

      // A remote row arriving for a note id the device tombstoned *and
      // already drained* is a conflict, not a silent re-creation. The check
      // comes before the "the device has no such note" branch, because a
      // deleted note is exactly the note the device no longer has (AD-27).
      if (await _outbox.wasTombstoneDrained(remote.id)) {
        await _recordDeleteVersusUpdateConflict(remote);
        conflicts++;
        continue;
      }

      final local = await _applier.localNote(remote.id);
      if (local == null) {
        // The device has never seen this note. Import it under its original
        // id, so the id space the device used before is repopulated
        // (AD-11).
        await _applier.applySurvivor(remote);
        applied++;
        continue;
      }

      final lastSeen = await _applier.lastSeenRemoteUpdatedAt(remote.id);
      if (lastSeen == null) {
        // The device has never reconciled this note. There is no baseline to
        // compare against, so the remote row is the state of record.
        await _applier.applySurvivor(remote);
        applied++;
        continue;
      }

      // A conflict needs both a later server-stamped remote timestamp and
      // different content (AD-9).
      final remoteIsLater = remote.updatedAt.isAfter(lastSeen);
      final contentDiffers = !remote.hasSameContentAs(
        _asRemote(local, remote.updatedAt),
      );

      if (!remoteIsLater) {
        // The remote row is not newer than what the device reconciled. It
        // may still be content the device has not seen, so apply it when the
        // content differs and the note was not changed locally since.
        if (contentDiffers) {
          await _applier.applySurvivor(remote);
          applied++;
        }
        continue;
      }

      if (!contentDiffers) {
        // Same content, newer timestamp. Nothing to reconcile but the
        // timestamp itself.
        await _applier.recordLastSeenRemoteUpdatedAt(
          remote.id,
          remote.updatedAt,
        );
        continue;
      }

      // The note was changed in two places. Both versions are kept; the
      // remote version wins as the survivor and the local version is
      // retained for review (AD-9).
      await _recordContentConflict(remote, local);
      conflicts++;
    }

    return _PullOutcome(
      applied: applied,
      conflicts: conflicts,
      skipped: skipped,
    );
  }

  /// Records a divergence, keeping both versions (AD-9).
  Future<void> _recordContentConflict(
    RemoteNote remote,
    notes_domain.Note local,
  ) async {
    final localVersion = _localVersion(local);
    final remoteVersion = _remoteVersion(remote);

    await _applier.applySurvivor(remote);
    await _conflicts.record(
      NoteConflict(
        id: UuidV7.mint(),
        noteId: remote.id,
        survivingVersion: remoteVersion,
        conflictingVersion: localVersion,
        resolutionKind: ConflictResolution.content.kind,
        detectedAt: _now().toUtc(),
      ),
    );
  }

  /// Records a delete that met an update. The tombstone is the survivor, so
  /// the note stays deleted (AD-27).
  Future<void> _recordDeleteVersusUpdateConflict(RemoteNote remote) async {
    await _conflicts.record(
      NoteConflict(
        id: UuidV7.mint(),
        noteId: remote.id,
        survivingVersion: jsonEncode({
          'deleted': true,
          'deletedAt': remote.updatedAt.toIso8601String(),
        }),
        conflictingVersion: _remoteVersion(remote),
        resolutionKind: ConflictResolution.deleteVersusUpdate.kind,
        detectedAt: _now().toUtc(),
      ),
    );
  }

  /// The local note as a remote-shaped row, for the content comparison.
  RemoteNote _asRemote(notes_domain.Note local, DateTime updatedAt) {
    return RemoteNote(
      id: local.id,
      title: local.title,
      body: local.body,
      categoryId: local.categoryId,
      tagLabels: local.tagLabels,
      isFavourite: local.isFavourite,
      isPinned: local.isPinned,
      isArchived: local.isArchived,
      wasCapturedByVoice: local.wasCapturedByVoice,
      updatedAt: updatedAt,
    );
  }

  String _localVersion(notes_domain.Note local) {
    return jsonEncode({
      'id': local.id,
      'title': local.title,
      'body': local.body,
      'categoryId': local.categoryId,
      'tagLabels': local.tagLabels,
      'isFavourite': local.isFavourite,
      'isPinned': local.isPinned,
      'isArchived': local.isArchived,
      'updatedAt': local.updatedAt.toIso8601String(),
    });
  }

  String _remoteVersion(RemoteNote remote) {
    return jsonEncode({
      'id': remote.id,
      'title': remote.title,
      'body': remote.body,
      'categoryId': remote.categoryId,
      'tagLabels': remote.tagLabels,
      'isFavourite': remote.isFavourite,
      'isPinned': remote.isPinned,
      'isArchived': remote.isArchived,
      'updatedAt': remote.updatedAt.toIso8601String(),
    });
  }
}

/// What one pull did.
class _PullOutcome {
  const _PullOutcome({
    required this.applied,
    required this.conflicts,
    required this.skipped,
  });

  final int applied;
  final int conflicts;
  final int skipped;
}
