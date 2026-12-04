import 'package:connectivity_plus/connectivity_plus.dart';

import '../domain/remote_note_gateway.dart';

/// The `connectivity_plus`-backed connectivity signal.
///
/// The signal only ever triggers the drain. It never gates a read — every
/// read resolves from the local database, so an offline device shows the
/// notes it already has (AD-3, AD-10).
class ConnectivitySignalImpl implements ConnectivitySignal {
  const ConnectivitySignalImpl(this._connectivity);

  final Connectivity _connectivity;

  @override
  Future<bool> isOnline() async {
    final results = await _connectivity.checkConnectivity();
    return _isOnlineResults(results);
  }

  @override
  Stream<bool> onChanged() {
    return _connectivity.onConnectivityChanged.map(_isOnlineResults);
  }

  bool _isOnlineResults(List<ConnectivityResult> results) {
    // A device can report several transports at once. It is online when any
    // of them is a real network path — `none` is the only offline state.
    return results.any((result) => result != ConnectivityResult.none);
  }
}
