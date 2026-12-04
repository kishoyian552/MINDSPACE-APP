import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mindspace/design_system/theme/mindspace_theme.dart';
import 'package:mindspace/features/home/domain/home_repository.dart';
import 'package:mindspace/features/home/presentation/home_screen.dart';

/// A fake repository whose contents the test controls.
class FakeHomeRepository implements HomeRepository {
  FakeHomeRepository({this.state = SyncState.upToDate, this.conflicts = 0});

  SyncState state;

  /// The number of conflicts the fake reports (AD-9).
  int conflicts;

  @override
  Future<List<NoteSummary>> recentNotes({int limit = 5}) async => const [];

  @override
  Future<HomeCounts> counts() async => const HomeCounts.empty();

  @override
  Future<SyncState> syncState() async => state;

  @override
  Future<int> conflictCount() async => conflicts;

  @override
  Future<List<NoteSummary>> search(String query, {int limit = 20}) async =>
      const [];
}

Widget _host(Widget child) {
  return MaterialApp(theme: MindspaceTheme.light(), home: child);
}

void main() {
  group('HomeScreen sync status', () {
    testWidgets('shows the real queue state, not a placeholder', (
      tester,
    ) async {
      final repository = FakeHomeRepository(state: SyncState.pending);

      await tester.pumpWidget(
        _host(
          RepositoryProvider<HomeRepository>.value(
            value: repository,
            child: const HomeScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Synchronisation'), findsOneWidget);
      expect(find.text('Pending changes'), findsOneWidget);
    });

    testWidgets('shows the offline state when the device is offline', (
      tester,
    ) async {
      final repository = FakeHomeRepository(state: SyncState.offline);

      await tester.pumpWidget(
        _host(
          RepositoryProvider<HomeRepository>.value(
            value: repository,
            child: const HomeScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Offline'), findsOneWidget);
    });

    testWidgets('shows the up-to-date state when the queue is empty', (
      tester,
    ) async {
      final repository = FakeHomeRepository();

      await tester.pumpWidget(
        _host(
          RepositoryProvider<HomeRepository>.value(
            value: repository,
            child: const HomeScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Up to date'), findsOneWidget);
    });

    testWidgets('surfaces the conflict count', (tester) async {
      final repository = FakeHomeRepository(conflicts: 3);

      await tester.pumpWidget(
        _host(
          RepositoryProvider<HomeRepository>.value(
            value: repository,
            child: const HomeScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('3'), findsOneWidget);
    });

    testWidgets('shows no conflict badge when there are no conflicts', (
      tester,
    ) async {
      final repository = FakeHomeRepository();

      await tester.pumpWidget(
        _host(
          RepositoryProvider<HomeRepository>.value(
            value: repository,
            child: const HomeScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // The badge is the only element labelled as a conflict count.
      expect(find.bySemanticsLabel('0 unresolved conflicts'), findsNothing);
    });
  });
}
