import 'package:flutter/widgets.dart';

import '../domain/sync_coordinator.dart';

/// The app-resume trigger for the drain (AD-10).
///
/// The drain runs on connectivity change, on app resume and on a periodic
/// interval. This listener supplies the resume one. It goes through the same
/// [SyncCoordinator] as the other triggers, so the process-wide mutex keeps
/// one drain running at a time (AD-26).
class SyncLifecycleListener extends WidgetsBindingObserver {
  SyncLifecycleListener(this._coordinator);

  final SyncCoordinator _coordinator;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      return;
    }
    _coordinator.runDrain();
  }
}
