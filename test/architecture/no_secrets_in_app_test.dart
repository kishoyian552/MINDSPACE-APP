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

/// A service-role key assigned to a variable.
final RegExp _serviceRoleKey = RegExp(
  'service_role\\s*[:=]\\s*[\'"][^\'"]+[\'"]',
);

void main() {
  group('the app carries no secret', () {
    test('no key-shaped literal is in lib/', () {
      // A Supabase key is a JWT — it starts with `eyJ`. A provider key
      // starts with `sk-`. Neither may be compiled into the app (AD-15,
      // C1).
      final offenders = <String>[];

      for (final file in _dartFilesUnder(_lib())) {
        final source = file.readAsStringSync();
        // A JWT-shaped literal: `eyJ` followed by base64.
        if (RegExp(r'eyJ[A-Za-z0-9_-]{20,}').hasMatch(source)) {
          offenders.add('${file.path}: a jwt-shaped literal');
        }
        // A provider key: `sk-` followed by at least twenty characters.
        if (RegExp(r'sk-[A-Za-z0-9_-]{20,}').hasMatch(source)) {
          offenders.add('${file.path}: a provider key');
        }
        // A service-role key assigned to a variable.
        if (_serviceRoleKey.hasMatch(source)) {
          offenders.add('${file.path}: a service-role key');
        }
      }

      expect(offenders, isEmpty, reason: 'no key-shaped literal in lib/');
    });

    test('no provider or service-role key is in the server directory', () {
      // The proxy uses the anon key plus the caller's own JWT. The
      // service-role key never enters the repository (AD-24).
      //
      // The check looks for a key-shaped *value*, not for the word: a test
      // that asserts the word is absent necessarily contains it.
      final server = Directory(
        '${Directory.current.path}${Platform.pathSeparator}server',
      );
      if (!server.existsSync()) {
        return;
      }

      final offenders = <String>[];
      for (final file in server.listSync(recursive: true).whereType<File>()) {
        if (!file.path.endsWith('.ts') && !file.path.endsWith('.sql')) {
          continue;
        }
        final source = file.readAsStringSync();
        // A JWT-shaped literal: `eyJ` followed by base64.
        if (RegExp(r'eyJ[A-Za-z0-9_-]{20,}').hasMatch(source)) {
          offenders.add('${file.path}: a jwt-shaped literal');
        }
        // A provider key: `sk-` followed by at least twenty characters.
        if (RegExp(r'sk-[A-Za-z0-9_-]{20,}').hasMatch(source)) {
          offenders.add('${file.path}: a provider key');
        }
        // A service-role key assigned to a variable.
        if (_serviceRoleKey.hasMatch(source)) {
          offenders.add('${file.path}: a service-role key');
        }
      }

      expect(offenders, isEmpty, reason: 'no key-shaped value in server/');
    });

    test('no note content reaches a print or a debugPrint', () {
      // AD-17: all logging goes through the one facade. A `print` or a
      // `debugPrint` outside the facade is a path by which note content, an
      // auth token or a transcript could reach the log.
      final offenders = <String>[];

      for (final file in _dartFilesUnder(_lib())) {
        if (file.path.endsWith('app_logger.dart')) {
          continue;
        }
        final source = file.readAsStringSync();
        for (final marker in const ['print(', 'debugPrint(']) {
          if (source.contains(marker)) {
            offenders.add('${file.path}: $marker');
          }
        }
      }

      expect(offenders, isEmpty, reason: 'only the logging facade prints');
    });
  });
}
