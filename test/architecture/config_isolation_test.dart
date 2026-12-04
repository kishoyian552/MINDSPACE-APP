import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The project's `lib/` directory.
Directory _lib() {
  final root = Directory.current;
  return Directory('${root.path}${Platform.pathSeparator}lib');
}

/// Every Dart file under `lib/`.
List<File> _dartFilesUnder(Directory directory) {
  return directory
      .listSync(recursive: true)
      .whereType<File>()
      .where((file) => file.path.endsWith('.dart'))
      .toList();
}

void main() {
  group('the compile-time configuration', () {
    test('only core/config.dart reads the environment', () {
      // AD-15: a single config module reads `String.fromEnvironment` for
      // the Supabase URL, anon key and proxy base URL. Every other module
      // reads configuration through its typed getters, so there is never a
      // second config path for the same value.
      final offenders = <String>[];

      for (final file in _dartFilesUnder(_lib())) {
        if (file.path.endsWith('config.dart') &&
            file.path.contains(
              '${Platform.pathSeparator}core${Platform.pathSeparator}',
            )) {
          continue;
        }
        final source = file.readAsStringSync();
        if (source.contains('String.fromEnvironment')) {
          offenders.add(file.path);
        }
      }

      expect(
        offenders,
        isEmpty,
        reason: 'only core/config.dart may read the environment',
      );
    });

    test('core/config.dart declares the three cloud values', () {
      final config = File(
        '${_lib().path}${Platform.pathSeparator}core${Platform.pathSeparator}config.dart',
      ).readAsStringSync();

      expect(config.contains('SUPABASE_URL'), isTrue);
      expect(config.contains('SUPABASE_ANON_KEY'), isTrue);
      expect(config.contains('PROXY_BASE_URL'), isTrue);
    });
  });
}
