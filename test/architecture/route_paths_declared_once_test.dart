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

/// The route paths the router declares.
const List<String> _routePaths = [
  '/',
  '/about',
  '/notes',
  '/notes/new',
  '/notes/:id',
  '/notes/:id/edit',
  '/sign-in',
  '/account',
];

void main() {
  group('the routes', () {
    test('a route path is declared once, in the router', () {
      // AD-6: go_router is the only router, route paths are declared once
      // and screens are reached by name, never by hand-built strings.
      final routerPath =
          '${_lib().path}${Platform.pathSeparator}app${Platform.pathSeparator}router.dart';
      final offenders = <String>[];

      for (final file in _dartFilesUnder(_lib())) {
        if (file.path == routerPath) {
          continue;
        }
        final source = file.readAsStringSync();
        for (final path in _routePaths) {
          // A quoted path literal outside the router is a hand-built path.
          if (source.contains("'$path'") || source.contains('"$path"')) {
            offenders.add('${file.path}: $path');
          }
        }
      }

      expect(offenders, isEmpty, reason: 'route paths live in the router');
    });

    test('every screen reaches a route by name', () {
      // A screen that pushes a path string has broken the "reached by name"
      // rule, and the path can drift from the router.
      final offenders = <String>[];

      for (final file in _dartFilesUnder(_lib())) {
        if (!file.path.contains(
          '${Platform.pathSeparator}presentation${Platform.pathSeparator}',
        )) {
          continue;
        }
        final source = file.readAsStringSync();
        if (source.contains('pushNamed(') && !source.contains('AppRoutes.')) {
          offenders.add(file.path);
        }
        if (source.contains('goNamed(') && !source.contains('AppRoutes.')) {
          offenders.add(file.path);
        }
      }

      expect(offenders, isEmpty, reason: 'screens reach routes by name');
    });
  });
}
