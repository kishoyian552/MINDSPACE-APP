import 'package:flutter_test/flutter_test.dart';
import 'package:mindspace/core/errors/mindspace_exception.dart';
import 'package:mindspace/features/notes/domain/note.dart';
import 'package:mindspace/features/notes/domain/note_repository.dart';
import 'package:mindspace/features/notes/presentation/notes_cubit.dart';

/// A hand-written fake for the note repository.
///
/// Fake over mock — the repository is a simple interface and the failure
/// modes are easier to express directly.
class FakeNoteRepository implements NoteRepository {
  FakeNoteRepository({this.notes = const [], this.categoryList = const []});

  List<NoteSummary> notes;
  List<Category> categoryList;
  Exception? readFailure;

  @override
  Future<List<NoteSummary>> list(NoteQuery query) async {
    if (readFailure != null) {
      throw readFailure!;
    }
    return notes;
  }

  @override
  Future<Note?> byIdAsNote(String id) async => null;

  @override
  Future<List<Category>> categories() async => categoryList;

  @override
  Future<List<Tag>> tags() async => const [];

  @override
  Future<HomeCounts> counts() async => const HomeCounts.empty();
}

NoteSummary _summary(String id, {String title = 'Note'}) {
  return NoteSummary(
    id: id,
    title: title,
    preview: 'Preview',
    modifiedAt: DateTime(2026, 11, 29),
  );
}

void main() {
  group('NotesCubit', () {
    test('starts in the initial state', () {
      final cubit = NotesCubit(FakeNoteRepository());
      expect(cubit.state, isA<NotesInitial>());
      cubit.close();
    });

    test('load emits loading then loaded', () async {
      final repository = FakeNoteRepository(
        notes: [_summary('a'), _summary('b')],
      );
      final cubit = NotesCubit(repository);

      final states = <NotesState>[];
      final subscription = cubit.stream.listen(states.add);

      await cubit.load();
      await Future<void>.delayed(Duration.zero);

      expect(states.first, isA<NotesLoading>());
      expect(cubit.state, isA<NotesLoaded>());
      expect((cubit.state as NotesLoaded).notes, hasLength(2));

      await subscription.cancel();
      await cubit.close();
    });

    test('a storage failure is reported as its own message', () async {
      final repository = FakeNoteRepository()
        ..readFailure = const StorageException(operation: 'list');
      final cubit = NotesCubit(repository);

      await cubit.load();

      expect(cubit.state, isA<NotesFailure>());
      expect(
        (cubit.state as NotesFailure).message,
        'Your notes could not be read.',
      );
      await cubit.close();
    });

    test('a migration failure is reported as its own message', () async {
      final repository = FakeNoteRepository()
        ..readFailure = const MigrationException();
      final cubit = NotesCubit(repository);

      await cubit.load();

      expect(
        (cubit.state as NotesFailure).message,
        'The local database could not be upgraded.',
      );
      await cubit.close();
    });

    test(
      'a search narrows the query and reports the search as active',
      () async {
        final cubit = NotesCubit(FakeNoteRepository(notes: [_summary('a')]));

        await cubit.load();
        await cubit.search('bread');

        final state = cubit.state as NotesLoaded;
        expect(state.query.text, 'bread');
        expect(state.isFiltered, isTrue);
        await cubit.close();
      },
    );

    test('clearing the filters resets the query', () async {
      final cubit = NotesCubit(FakeNoteRepository(notes: [_summary('a')]));

      await cubit.load();
      await cubit.search('bread');
      await cubit.clearFilters();

      final state = cubit.state as NotesLoaded;
      expect(state.query.text, isEmpty);
      expect(state.isFiltered, isFalse);
      await cubit.close();
    });

    test('the favourite filter is applied to the query', () async {
      final cubit = NotesCubit(FakeNoteRepository(notes: [_summary('a')]));

      await cubit.load();
      await cubit.filterFavourite(true);

      expect((cubit.state as NotesLoaded).query.isFavourite, isTrue);
      await cubit.close();
    });

    test('the voice-captured filter is applied to the query', () async {
      final cubit = NotesCubit(FakeNoteRepository(notes: [_summary('a')]));

      await cubit.load();
      await cubit.filterCaptured(true);

      expect((cubit.state as NotesLoaded).query.wasCapturedByVoice, isTrue);
      await cubit.close();
    });

    test('the sort order is applied to the query', () async {
      final cubit = NotesCubit(FakeNoteRepository(notes: [_summary('a')]));

      await cubit.load();
      await cubit.sortBy(NoteSort.titleAscending);

      expect((cubit.state as NotesLoaded).query.sort, NoteSort.titleAscending);
      await cubit.close();
    });
  });
}
