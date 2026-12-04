import '../../../core/logging/app_logger.dart';
import '../../sync/domain/remote_note_gateway.dart';
import '../../sync/domain/sync_coordinator.dart';
import '../domain/auth_use_cases.dart';

/// The restore, run through the sync epic's drain.
///
/// The drain's pull is the only code permitted to write a remote row into
/// the local store, and it imports each row under its original
/// device-generated id (AD-11, AD-28). This class asks for that drain and
/// reports what came back — it does not import anything itself.
class CloudRestoreTrigger implements RestoreTrigger {
  const CloudRestoreTrigger({required this.coordinator, required this.gateway});

  /// The sync epic's coordinator — the one place the drain is started from.
  final SyncCoordinator coordinator;

  /// The remote note mirror.
  final RemoteNoteGateway gateway;

  @override
  Future<int> restore() async {
    // The drain's pull runs before its push, so a tombstone that has not
    // drained yet outranks the remote row it would resurrect (AD-27).
    final outcome = await coordinator.drainNow();
    // `pulled` is how many remote rows were written into the local store —
    // which is exactly how many notes came back from the cloud.
    AppLogger.count('sync.restored', outcome.pulled);
    return outcome.pulled;
  }

  @override
  Future<int> remoteNoteCount() async {
    final ids = await gateway.remoteNoteIds();
    return ids.length;
  }
}
