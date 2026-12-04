import 'package:workmanager/workmanager.dart';

import '../../../core/logging/app_logger.dart';
import '../../../app/composition_root.dart';
import '../domain/outbox_drain.dart';
import '../domain/sync_coordinator.dart';

/// The name of the background task the WorkManager worker runs.
const String kBackgroundDrainTask = 'mindspace.outbox.drain';

/// The unique name of the periodic work.
///
/// The WorkManager unique work name is one of the two single-flight
/// mechanisms AD-26 allows: `ExistingWorkPolicy.KEEP` means a second
/// registration does not queue a second worker, and the drain's own
/// process-wide mutex covers the in-app triggers.
const String kDrainUniqueName = 'mindspace-outbox-drain';

/// The periodic drain's interval. Android's floor for a periodic task is
/// fifteen minutes.
const Duration kDrainFrequency = Duration(minutes: 15);

/// Registers the background drain with WorkManager (AD-10).
///
/// The drain runs as a WorkManager job, triggered by connectivity change, by
/// app resume and by a periodic interval, so it continues after the app
/// process is killed on Android 14.
///
/// The `dataSync` foreground-service type stays off: a periodic worker that
/// claims and drains the queue satisfies the requirement, and enabling it
/// would make Google Play treat the app as a special type requiring a
/// declaration form and a demonstration video (AD-10).
Future<void> registerBackgroundDrain() async {
  await Workmanager().initialize(callbackDispatcher);

  await Workmanager().registerPeriodicTask(
    kDrainUniqueName,
    kBackgroundDrainTask,
    frequency: kDrainFrequency,
    existingWorkPolicy: ExistingPeriodicWorkPolicy.update,
    constraints: Constraints(networkType: NetworkType.connected),
    backoffPolicy: BackoffPolicy.exponential,
    backoffPolicyDelay: const Duration(minutes: 15),
  );

  AppLogger.operation('sync.workmanager.registered');
}

/// The entry point the WorkManager worker invokes.
///
/// It runs in a headless engine, so it wires its own dependencies rather than
/// reading the app's composition root.
@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((taskName, inputData) async {
    if (taskName != kBackgroundDrainTask) {
      return true;
    }
    return _runBackgroundDrain();
  });
}

/// Runs one drain in the background isolate.
Future<bool> _runBackgroundDrain() async {
  try {
    await configureDependencies();
    final coordinator = locator<SyncCoordinator>();
    await coordinator.runDrain();
    return true;
  } on Exception {
    // The entries stay claimable, so the next scheduled run picks them up
    // (AD-10).
    AppLogger.error('sync.background');
    return false;
  }
}

/// Whether the drain can run in this process — used by the integration tests
/// to await a drain without reaching into the composition root.
Future<DrainOutcome> drainOnce() => locator<SyncCoordinator>().drain.drain();
