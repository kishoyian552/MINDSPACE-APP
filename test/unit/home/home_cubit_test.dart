import 'package:flutter_test/flutter_test.dart';
import 'package:mindspace/core/errors/mindspace_exception.dart';
import 'package:mindspace/features/home/domain/home_repository.dart';
import 'package:mindspace/features/home/presentation/home_cubit.dart';

/// A hand-written fake of the home repository (AD-22 — fakes live in test/).
class FakeHomeRepository implements HomeRepository {
  FakeHomeRepository({
    this.notes = const [],
    this.homeCounts = const HomeCounts.empty(),
    this.state = SyncState.upToDate,
    this.conflicts = 0,
    this.failure,
  });

  List<NoteSummary> notes;
  HomeCounts homeCounts;
  SyncState state;

  /// The number of conflicts the fake reports (AD-9).
  int conflicts;

  /// When set, every read throws it.
  Object? failure;

  int recentCalls = 0;
  int searchCalls = 0;
  String? lastQuery;

  @override
  Future<List<NoteSummary>> recentNotes({int limit = 5}) async {
    recentCalls++;
    if (failure != null) {
      throw failure!;
    }
    return notes.take(limit).toList();
  }

  @override
  Future<HomeCounts> counts() async {
    if (failure != null) {
      throw failure!;
    }
    return homeCounts;
  }

  @override
  Future<SyncState> syncState() async {
    if (failure != null) {
      throw failure!;
    }
    return state;
  }

  @override
  Future<int> conflictCount() async {
    if (failure != null) {
      throw failure!;
    }
    return conflicts;
  }

  @override
  Future<List<NoteSummary>> search(String query, {int limit = 20}) async {
    searchCalls++;
    lastQuery = query;
    if (failure != null) {
      throw failure!;
    }
    if (query.trim().isEmpty) {
      return const [];
    }
    return notes
        .where(
          (note) =>
              note.title.toLowerCase().contains(query.toLowerCase()) ||
              note.preview.toLowerCase().contains(query.toLowerCase()),
        )
        .take(limit)
        .toList();
  }
}

NoteSummary _note(String id, String title) {
  return NoteSummary(
    id: id,
    title: title,
    preview: 'preview of $title',
    modifiedAt: DateTime(2026, 11, 27),
  );
}

void main() {
  group('HomeCubit', () {
    test('starts in the initial state', () {
      final cubit = HomeCubit(FakeHomeRepository());
      expect(cubit.state, isA<HomeInitial>());
      cubit.close();
    });

    test('load emits loading then loaded', () async {
      final repository = FakeHomeRepository(
        notes: [_note('1', 'First'), _note('2', 'Second')],
        homeCounts: const HomeCounts(
          all: 2,
          saved: 1,
          recentlyCaptured: 0,
          categories: 3,
        ),
        state: SyncState.pending,
      );
      final cubit = HomeCubit(repository);

      final states = <HomeState>[];
      final subscription = cubit.stream.listen(states.add);

      await cubit.load();
      await Future<void>.delayed(Duration.zero);

      expect(states.first, isA<HomeLoading>());
      expect(cubit.state, isA<HomeLoaded>());

      final loaded = cubit.state as HomeLoaded;
      expect(loaded.counts.all, 2);
      expect(loaded.counts.categories, 3);
      expect(loaded.recentNotes, hasLength(2));
      expect(loaded.syncState, SyncState.pending);
      expect(loaded.isSearching, isFalse);

      await subscription.cancel();
      cubit.close();
    });

    test('load carries the conflict count into the loaded state', () async {
      final repository = FakeHomeRepository(conflicts: 2);
      final cubit = HomeCubit(repository);

      await cubit.load();

      final loaded = cubit.state as HomeLoaded;
      expect(loaded.conflictCount, 2);

      await cubit.close();
    });

    test('load emits a failure when the store cannot be read', () async {
      final repository = FakeHomeRepository(failure: const StorageException());
      final cubit = HomeCubit(repository);

      await cubit.load();

      expect(cubit.state, isA<HomeFailure>());
      expect(
        (cubit.state as HomeFailure).message,
        contains('could not be read'),
      );
      cubit.close();
    });

    test('a migration failure is reported as its own message', () async {
      final repository = FakeHomeRepository(
        failure: const MigrationException(),
      );
      final cubit = HomeCubit(repository);

      await cubit.load();

      expect(cubit.state, isA<HomeFailure>());
      expect(
        (cubit.state as HomeFailure).message,
        contains('could not be upgraded'),
      );
      cubit.close();
    });

    test(
      'search returns matching notes and enters the searching state',
      () async {
        final repository = FakeHomeRepository(
          notes: [_note('1', 'Groceries'), _note('2', 'Work notes')],
        );
        final cubit = HomeCubit(repository);
        await cubit.load();

        await cubit.search('work');

        final loaded = cubit.state as HomeLoaded;
        expect(loaded.isSearching, isTrue);
        expect(loaded.searchResults, hasLength(1));
        expect(loaded.searchResults!.first.title, 'Work notes');
        expect(repository.lastQuery, 'work');
        cubit.close();
      },
    );

    test(
      'an empty query clears the search rather than returning nothing',
      () async {
        final repository = FakeHomeRepository(notes: [_note('1', 'Groceries')]);
        final cubit = HomeCubit(repository);
        await cubit.load();
        await cubit.search('groceries');
        expect((cubit.state as HomeLoaded).isSearching, isTrue);

        await cubit.search('   ');

        final loaded = cubit.state as HomeLoaded;
        expect(loaded.isSearching, isFalse);
        expect(loaded.searchResults, isNull);
        cubit.close();
      },
    );

    test('clearSearch returns to the home content', () async {
      final repository = FakeHomeRepository(notes: [_note('1', 'Groceries')]);
      final cubit = HomeCubit(repository);
      await cubit.load();
      await cubit.search('groceries');

      cubit.clearSearch();

      expect((cubit.state as HomeLoaded).isSearching, isFalse);
      cubit.close();
    });
  });
}
