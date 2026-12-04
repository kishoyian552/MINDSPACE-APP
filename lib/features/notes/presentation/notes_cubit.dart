import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/errors/mindspace_exception.dart';
import '../../../core/logging/app_logger.dart';
import '../domain/note.dart';
import '../domain/note_repository.dart';

/// The note list's state — a sealed hierarchy with exhaustive switches
/// (AD-6).
sealed class NotesState {
  const NotesState();
}

/// The first load, before anything has been read.
final class NotesInitial extends NotesState {
  const NotesInitial();
}

/// A read is in flight.
final class NotesLoading extends NotesState {
  const NotesLoading();
}

/// The list, read from the local store.
final class NotesLoaded extends NotesState {
  const NotesLoaded({
    required this.notes,
    required this.categories,
    required this.query,
  });

  final List<NoteSummary> notes;
  final List<Category> categories;
  final NoteQuery query;

  /// Whether a filter or a keyword is narrowing the list.
  bool get isFiltered => query.hasFilters || query.text.trim().isNotEmpty;

  NotesLoaded copyWith({
    List<NoteSummary>? notes,
    List<Category>? categories,
    NoteQuery? query,
  }) {
    return NotesLoaded(
      notes: notes ?? this.notes,
      categories: categories ?? this.categories,
      query: query ?? this.query,
    );
  }
}

/// A read failed. The failure is named, never swallowed (AD-18).
final class NotesFailure extends NotesState {
  const NotesFailure({required this.message});

  final String message;
}

/// Reads the note list from the local store.
///
/// Every read resolves locally and never waits on a network call (AD-3).
class NotesCubit extends Cubit<NotesState> {
  NotesCubit(this._repository) : super(const NotesInitial());

  final NoteRepository _repository;

  NoteQuery _query = const NoteQuery();

  /// Loads the list and the categories the filter offers.
  Future<void> load() async {
    emit(const NotesLoading());
    try {
      final notes = await _repository.list(_query);
      final categories = await _repository.categories();

      emit(NotesLoaded(notes: notes, categories: categories, query: _query));
      AppLogger.count('notes.list', notes.length);
    } on StorageException {
      emit(const NotesFailure(message: 'Your notes could not be read.'));
    } on MigrationException {
      emit(
        const NotesFailure(
          message: 'The local database could not be upgraded.',
        ),
      );
    } on Exception {
      emit(const NotesFailure(message: 'Something went wrong loading notes.'));
    }
  }

  /// Runs a keyword search against the local store.
  Future<void> search(String text) async {
    _query = _query.copyWith(text: text);
    await _refresh();
  }

  /// Narrows the list to a category, or clears the category filter.
  Future<void> filterByCategory(String? categoryId) async {
    _query = categoryId == null
        ? _query.copyWith(clearCategory: true)
        : _query.copyWith(categoryId: categoryId);
    await _refresh();
  }

  /// Narrows the list to the favourited notes, or clears the filter.
  Future<void> filterFavourite(bool isFavourite) async {
    _query = _query.copyWith(isFavourite: isFavourite);
    await _refresh();
  }

  /// Narrows the list to the voice-captured notes, or clears the filter.
  Future<void> filterCaptured(bool wasCaptured) async {
    _query = _query.copyWith(wasCapturedByVoice: wasCaptured);
    await _refresh();
  }

  /// Changes the order the list is read in.
  Future<void> sortBy(NoteSort sort) async {
    _query = _query.copyWith(sort: sort);
    await _refresh();
  }

  /// Clears every filter and the keyword.
  Future<void> clearFilters() async {
    _query = const NoteQuery();
    await _refresh();
  }

  Future<void> _refresh() async {
    final current = state;
    if (current is NotesLoaded) {
      emit(current.copyWith(query: _query));
    }
    await load();
  }
}
