import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/errors/mindspace_exception.dart';
import '../../../core/logging/app_logger.dart';
import '../domain/home_repository.dart';

/// The home screen's state — a sealed hierarchy with exhaustive switches
/// (AD-6).
sealed class HomeState {
  const HomeState();
}

/// The first load, before anything has been read.
final class HomeInitial extends HomeState {
  const HomeInitial();
}

/// A read is in flight.
final class HomeLoading extends HomeState {
  const HomeLoading();
}

/// The home screen's content, read from the local store.
final class HomeLoaded extends HomeState {
  const HomeLoaded({
    required this.counts,
    required this.recentNotes,
    required this.syncState,
    this.conflictCount = 0,
    this.searchResults,
    this.searchQuery = '',
  });

  final HomeCounts counts;
  final List<NoteSummary> recentNotes;
  final SyncState syncState;

  /// The number of conflicts awaiting the user's attention (AD-9).
  final int conflictCount;

  /// The results of the current search, or null when no search is running.
  final List<NoteSummary>? searchResults;
  final String searchQuery;

  bool get isSearching => searchResults != null;

  HomeLoaded copyWith({
    HomeCounts? counts,
    List<NoteSummary>? recentNotes,
    SyncState? syncState,
    int? conflictCount,
    List<NoteSummary>? searchResults,
    String? searchQuery,
    bool clearSearch = false,
  }) {
    return HomeLoaded(
      counts: counts ?? this.counts,
      recentNotes: recentNotes ?? this.recentNotes,
      syncState: syncState ?? this.syncState,
      conflictCount: conflictCount ?? this.conflictCount,
      searchResults: clearSearch ? null : (searchResults ?? this.searchResults),
      searchQuery: clearSearch ? '' : (searchQuery ?? this.searchQuery),
    );
  }
}

/// A read failed. The failure is named, never swallowed (AD-18).
final class HomeFailure extends HomeState {
  const HomeFailure({required this.message});

  final String message;
}

/// Reads the home screen's content from the local store.
class HomeCubit extends Cubit<HomeState> {
  HomeCubit(this._repository) : super(const HomeInitial());

  final HomeRepository _repository;

  /// Loads the home screen's content.
  Future<void> load() async {
    emit(const HomeLoading());
    try {
      final counts = await _repository.counts();
      final recent = await _repository.recentNotes();
      final sync = await _repository.syncState();
      final conflicts = await _repository.conflictCount();

      emit(
        HomeLoaded(
          counts: counts,
          recentNotes: recent,
          syncState: sync,
          conflictCount: conflicts,
        ),
      );
      AppLogger.count('home.notes', recent.length);
    } on StorageException {
      emit(const HomeFailure(message: 'Your notes could not be read.'));
    } on MigrationException {
      emit(
        const HomeFailure(message: 'The local database could not be upgraded.'),
      );
    } on Exception {
      emit(const HomeFailure(message: 'Something went wrong loading notes.'));
    }
  }

  /// Runs a keyword search against the local store.
  Future<void> search(String query) async {
    final current = state;
    if (current is! HomeLoaded) {
      return;
    }

    if (query.trim().isEmpty) {
      emit(current.copyWith(clearSearch: true));
      return;
    }

    try {
      final results = await _repository.search(query);
      emit(current.copyWith(searchResults: results, searchQuery: query));
      AppLogger.count('home.search', results.length);
    } on StorageException {
      emit(const HomeFailure(message: 'Your notes could not be searched.'));
    } on Exception {
      emit(
        const HomeFailure(message: 'Something went wrong running that search.'),
      );
    }
  }

  /// Clears the search and returns to the home content.
  void clearSearch() {
    final current = state;
    if (current is! HomeLoaded) {
      return;
    }
    emit(current.copyWith(clearSearch: true));
  }
}
