import 'package:flutter/foundation.dart';

/// The one logging facade (AD-17).
///
/// Every call site in the app logs through this class. It accepts structured,
/// non-content fields only: a route or operation name, an error kind, a
/// duration or a count. It never receives a note body, an auth token or a
/// transcript, and it has no path to write one.
///
/// In debug builds it writes to logcat. In release builds it writes nothing
/// at all and there is no crash reporter that transmits content off-device.
abstract final class AppLogger {
  /// A named operation, such as `outbox.drain`.
  static void operation(String name) {
    _write('operation', name);
  }

  /// A named route on the proxy, such as `POST /v1/summarize`.
  static void route(String name, {required int status}) {
    _write('route', '$name status=$status');
  }

  /// A failure, identified by its kind from the AD-18 taxonomy — never by its
  /// content.
  static void error(String kind) {
    _write('error', kind);
  }

  /// How long an operation took, in milliseconds.
  static void duration(String name, int milliseconds) {
    _write('duration', '$name ${milliseconds}ms');
  }

  /// A count of items, such as the number of outbox entries drained.
  static void count(String name, int value) {
    _write('count', '$name $value');
  }

  static void _write(String field, String value) {
    if (!kDebugMode) {
      return;
    }
    debugPrint('[$field] $value');
  }
}
