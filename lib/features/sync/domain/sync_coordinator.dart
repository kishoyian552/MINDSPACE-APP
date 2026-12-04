import 'dart:async';

import '../../../core/logging/app_logger.dart';
import 'outbox_drain.dart';
import 'remote_note_gateway.dart';

/// The sync coordinator — the one place the drain is started from.
///
/// Three triggers reach it: a connectivity change, an app resume and the
/// WorkManager periodic worker (AD-10). All three go through the same
/// [OutboxDrain], which holds the process-wide mutex, so at most one drain
/// runs at a time (AD-26).
class SyncCoordinator {
  SyncCoordinator({required this.drain, required this.connectivity});

  final OutboxDrain drain;
  final ConnectivitySignal connectivity;

  StreamSubscription<bool>? _connectivitySubscription;
  bool _started = false;

  /// Starts the connectivity trigger.
  ///
  /// The signal only triggers a drain; it never gates a read (AD-3).
  void start() {
    if (_started) {
      return;
    }
    _started = true;

    _connectivitySubscription = connectivity.onChanged().listen((isOnline) {
      if (!isOnline) {
        return;
      }
      unawaited(runDrain());
    });
  }

  /// Stops the connectivity trigger.
  Future<void> dispose() async {
    _started = false;
    await _connectivitySubscription?.cancel();
    _connectivitySubscription = null;
  }

  /// Runs one drain, ignoring its outcome.
  ///
  /// This is the callback the WorkManager worker and the app-resume trigger
  /// use. A drain that fails leaves its entries claimable, so the next
  /// trigger picks them up (AD-10).
  Future<void> runDrain() async {
    try {
      final outcome = await drain.drain();
      if (outcome.failed > 0) {
        AppLogger.count('sync.failed', outcome.failed);
      }
    } on Exception {
      AppLogger.error('sync.drain');
    }
  }

  /// Runs one drain and reports its outcome.
  ///
  /// The cloud account epic calls this after a sign-in, so the AD-11 restore
  /// repopulates the device's id space from the cloud mirror. The drain's
  /// pull is the only path that imports a remote row into the local store,
  /// so the restore needs no second import path (AD-11, AD-3).
  ///
  /// Unlike [runDrain], a failure here is reported to the caller rather than
  /// swallowed — the caller needs to tell the user that the restore did not
  /// finish.
  Future<DrainOutcome> drainNow() => drain.drain();
}
