import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mindspace/design_system/theme/mindspace_theme.dart';
import 'package:mindspace/features/notes/domain/note.dart';
import 'package:mindspace/features/notes/domain/note_repository.dart';
import 'package:mindspace/features/notes/presentation/notes_list_screen.dart';

/// A fake repository whose contents the test controls.
///
/// It filters by keyword the way the real store's LIKE query does, so a
/// search in the test behaves as it does on the device.
class FakeNoteRepository implements NoteRepository {
  List<NoteSummary> notes = const [];

  @override
  Future<List<NoteSummary>> list(NoteQuery query) async {
    final text = query.text.trim().toLowerCase();
    if (text.isEmpty) {
      return notes;
    }
    return notes
        .where(
          (note) =>
              note.title.toLowerCase().contains(text) ||
              note.preview.toLowerCase().contains(text),
        )
        .toList();
  }

  @override
  Future<Note?> byIdAsNote(String id) async => null;

  @override
  Future<List<Category>> categories() async => const [];

  @override
  Future<List<Tag>> tags() async => const [];

  @override
  Future<HomeCounts> counts() async => const HomeCounts.empty();
}

NoteSummary _summary(String id, String title) {
  return NoteSummary(
    id: id,
    title: title,
    preview: 'Preview of $title',
    modifiedAt: DateTime(2026, 11, 29),
  );
}

/// Wraps [child] in the app's theme so the design tokens resolve.
Widget _host(Widget child) {
  return MaterialApp(theme: MindspaceTheme.light(), home: child);
}

void main() {
  group('NotesListScreen', () {
    testWidgets('shows the empty state when the store holds no notes', (
      tester,
    ) async {
      final repository = FakeNoteRepository();

      await tester.pumpWidget(
        _host(
          _RepositoryScope(
            repository: repository,
            child: const NotesListScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('No notes yet'), findsOneWidget);
      expect(find.text('Notes'), findsOneWidget);
    });

    testWidgets('renders a card for each note in the store', (tester) async {
      final repository = FakeNoteRepository()
        ..notes = [_summary('a', 'First note'), _summary('b', 'Second note')];

      await tester.pumpWidget(
        _host(
          _RepositoryScope(
            repository: repository,
            child: const NotesListScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('First note'), findsOneWidget);
      expect(find.text('Second note'), findsOneWidget);
      expect(find.text('No notes yet'), findsNothing);
    });

    testWidgets('shows the no-matches state when a search finds nothing', (
      tester,
    ) async {
      final repository = FakeNoteRepository()
        ..notes = [_summary('a', 'First note')];

      await tester.pumpWidget(
        _host(
          _RepositoryScope(
            repository: repository,
            child: const NotesListScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'nothing matches this');
      await tester.pumpAndSettle();

      expect(find.text('No matches'), findsOneWidget);
    });

    testWidgets('offers the new-note action', (tester) async {
      final repository = FakeNoteRepository();

      await tester.pumpWidget(
        _host(
          _RepositoryScope(
            repository: repository,
            child: const NotesListScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('New note'), findsOneWidget);
    });
  });
}

/// Supplies the repository to the screen under test.
class _RepositoryScope extends StatelessWidget {
  const _RepositoryScope({required this.repository, required this.child});

  final NoteRepository repository;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return RepositoryProvider<NoteRepository>.value(
      value: repository,
      child: child,
    );
  }
}
