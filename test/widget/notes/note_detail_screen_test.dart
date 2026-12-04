import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mindspace/design_system/theme/mindspace_theme.dart';
import 'package:mindspace/features/home/domain/home_repository.dart';
import 'package:mindspace/features/notes/domain/category_writer.dart';
import 'package:mindspace/features/notes/domain/create_note.dart';
import 'package:mindspace/features/notes/domain/note.dart';
import 'package:mindspace/features/notes/domain/note_repository.dart';
import 'package:mindspace/features/notes/presentation/note_detail_screen.dart';
import 'package:mindspace/features/sync/data/sync_state_port.dart';
import 'package:mindspace/features/sync/domain/outbox_entry.dart';

/// A fake note repository holding one note.
class FakeNoteRepository implements NoteRepository {
  FakeNoteRepository(this.note);

  final Note note;

  @override
  Future<List<NoteSummary>> list(NoteQuery query) async => const [];

  @override
  Future<Note?> byIdAsNote(String id) async => id == note.id ? note : null;

  @override
  Future<List<Category>> categories() async => const [];

  @override
  Future<List<Tag>> tags() async => const [];

  @override
  Future<HomeCounts> counts() async => const HomeCounts.empty();
}

/// A fake outbox reader holding the conflicts the test controls.
class FakeOutboxStateReader implements OutboxStateReader {
  FakeOutboxStateReader(this.conflicts);

  final List<NoteConflict> conflicts;

  @override
  Future<SyncState> readState() async => SyncState.upToDate;

  @override
  Future<int> conflictCount() async => conflicts.length;

  @override
  Future<List<NoteConflict>> conflictsFor(String noteId) async =>
      conflicts.where((conflict) => conflict.noteId == noteId).toList();
}

Note _note() {
  return Note(
    id: 'note-1',
    title: 'The surviving note',
    body: 'The body that won.',
    createdAt: DateTime.utc(2026, 11, 29),
    updatedAt: DateTime.utc(2026, 11, 29),
  );
}

NoteConflict _conflict() {
  return NoteConflict(
    id: 'conflict-1',
    noteId: 'note-1',
    survivingVersion:
        '{"title":"The surviving note","body":"The body that won."}',
    conflictingVersion: '{"title":"The retained note","body":"The body kept."}',
    resolutionKind: 'content',
    detectedAt: DateTime.utc(2026, 11, 29, 18),
  );
}

void main() {
  group('NoteDetailScreen conflict review', () {
    testWidgets('shows no conflict notice when there is no conflict', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          _scope(
            conflicts: const [],
            child: const NoteDetailScreen(noteId: 'note-1'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('The surviving note'), findsOneWidget);
      expect(find.textContaining('A conflict occurred'), findsNothing);
    });

    testWidgets('shows the retained version when a conflict was recorded', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          _scope(
            conflicts: [_conflict()],
            child: const NoteDetailScreen(noteId: 'note-1'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // The app tells the user which version won and that a conflict
      // occurred (AD-9).
      expect(find.textContaining('A conflict occurred'), findsOneWidget);
      expect(find.text('The version kept for review:'), findsOneWidget);
      expect(find.text('The retained note'), findsOneWidget);
      expect(find.text('The body kept.'), findsOneWidget);
    });

    testWidgets('names the surviving version on the note itself', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          _scope(
            conflicts: [_conflict()],
            child: const NoteDetailScreen(noteId: 'note-1'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // The survivor is the live note; the other version is retained.
      expect(find.text('The surviving note'), findsOneWidget);
      expect(find.text('The body that won.'), findsOneWidget);
    });

    testWidgets('shows the deletion case without a retained body', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          _scope(
            conflicts: [
              NoteConflict(
                id: 'conflict-2',
                noteId: 'note-1',
                survivingVersion: '{"deleted":true}',
                conflictingVersion: '{"title":"Edited elsewhere"}',
                resolutionKind: 'delete_vs_update',
                detectedAt: DateTime.utc(2026, 11, 29, 18),
              ),
            ],
            child: const NoteDetailScreen(noteId: 'note-1'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('A conflict occurred'), findsOneWidget);
      expect(find.textContaining('deleted on this device'), findsOneWidget);
    });
  });
}

Widget _host(Widget child) {
  return MaterialApp(theme: MindspaceTheme.light(), home: child);
}

/// Supplies every dependency the note detail screen reads.
Widget _scope({required List<NoteConflict> conflicts, required Widget child}) {
  final note = _note();
  return MultiRepositoryProvider(
    providers: [
      RepositoryProvider<NoteRepository>.value(value: FakeNoteRepository(note)),
      RepositoryProvider<NoteWriter>.value(value: _FakeNoteWriter()),
      RepositoryProvider<CategoryWriter>.value(value: _FakeCategoryWriter()),
      RepositoryProvider<CreateNote>.value(
        value: CreateNote(_FakeNoteWriter()),
      ),
      RepositoryProvider<OutboxStateReader>.value(
        value: FakeOutboxStateReader(conflicts),
      ),
    ],
    child: child,
  );
}

/// A writer the test never calls.
class _FakeNoteWriter implements NoteWriter {
  @override
  Future<Note> create({
    required String title,
    required String body,
    String? id,
    String? categoryId,
    List<String> tagLabels = const [],
    bool wasCapturedByVoice = false,
  }) async {
    throw UnimplementedError();
  }

  @override
  Future<Note> update(
    String id, {
    String? title,
    String? body,
    String? categoryId,
    bool clearCategory = false,
    List<String>? tagLabels,
  }) async {
    throw UnimplementedError();
  }

  @override
  Future<void> delete(String id) async {
    throw UnimplementedError();
  }

  @override
  Future<Note> setFavourite(String id, bool isFavourite) async {
    throw UnimplementedError();
  }

  @override
  Future<Note> setPinned(String id, bool isPinned) async {
    throw UnimplementedError();
  }

  @override
  Future<Note> setArchived(String id, bool isArchived) async {
    throw UnimplementedError();
  }
}

/// A category and tag writer the test never calls.
class _FakeCategoryWriter implements CategoryWriter {
  @override
  Future<Category> createCategory({required String label, String? id}) async {
    throw UnimplementedError();
  }

  @override
  Future<Category> renameCategory(String id, {required String label}) async {
    throw UnimplementedError();
  }

  @override
  Future<void> deleteCategory(String id) async {
    throw UnimplementedError();
  }

  @override
  Future<Tag> createTag({required String label, String? id}) async {
    throw UnimplementedError();
  }
}
