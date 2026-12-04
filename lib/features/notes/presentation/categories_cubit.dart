import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/errors/mindspace_exception.dart';
import '../../../core/logging/app_logger.dart';
import '../domain/category_writer.dart';
import '../domain/note.dart';
import '../domain/note_repository.dart';

/// The categories screen's state — a sealed hierarchy with exhaustive
/// switches (AD-6).
sealed class CategoriesState {
  const CategoriesState();
}

/// The categories are being read.
final class CategoriesLoading extends CategoriesState {
  const CategoriesLoading();
}

/// The categories, and how many notes each one holds.
final class CategoriesLoaded extends CategoriesState {
  const CategoriesLoaded({
    required this.categories,
    required this.noteCounts,
    this.busy = false,
    this.message,
  });

  /// The categories, in the order the store returns them.
  final List<Category> categories;

  /// How many notes each category holds, keyed by the category's id.
  final Map<String, int> noteCounts;

  /// True while a category is being created, renamed or deleted.
  final bool busy;

  /// A message to show — a failure, or why a delete was refused.
  final String? message;

  CategoriesLoaded copyWith({
    List<Category>? categories,
    Map<String, int>? noteCounts,
    bool? busy,
    String? message,
    bool clearMessage = false,
  }) {
    return CategoriesLoaded(
      categories: categories ?? this.categories,
      noteCounts: noteCounts ?? this.noteCounts,
      busy: busy ?? this.busy,
      message: clearMessage ? null : (message ?? this.message),
    );
  }
}

/// The categories could not be read.
final class CategoriesFailure extends CategoriesState {
  const CategoriesFailure({required this.message});

  final String message;
}

/// Reads and writes the categories.
///
/// A category is **device-local** — the outbox is note-keyed, so a category
/// row's own existence never reaches the cloud (AD-4, AD-28). A note's
/// reference to one does.
class CategoriesCubit extends Cubit<CategoriesState> {
  CategoriesCubit({required this._repository, required this._writer})
    : super(const CategoriesLoading());

  final NoteRepository _repository;
  final CategoryWriter _writer;

  /// Reads the categories and their note counts.
  Future<void> load() async {
    emit(const CategoriesLoading());
    try {
      final categories = await _repository.categories();
      final counts = await _countNotes();
      emit(CategoriesLoaded(categories: categories, noteCounts: counts));
    } on StorageException {
      emit(
        const CategoriesFailure(message: 'Your categories could not be read.'),
      );
    } on Exception {
      emit(
        const CategoriesFailure(message: 'Something went wrong loading them.'),
      );
    }
  }

  /// Creates a category.
  ///
  /// It returns true when the category was created.
  Future<bool> create(String label) async {
    final current = state;
    if (current is! CategoriesLoaded || current.busy) {
      return false;
    }
    emit(current.copyWith(busy: true, clearMessage: true));

    try {
      await _writer.createCategory(label: label);
      AppLogger.operation('categories.create');
      await load();
      return true;
    } on StorageException catch (error) {
      emit(
        current.copyWith(
          busy: false,
          message: error.operation == 'duplicate_label'
              ? 'A category with that name already exists.'
              : 'That category could not be created.',
        ),
      );
      return false;
    } on Exception {
      emit(
        current.copyWith(
          busy: false,
          message: 'That category could not be created.',
        ),
      );
      return false;
    }
  }

  /// Renames a category.
  Future<bool> rename(String id, String label) async {
    final current = state;
    if (current is! CategoriesLoaded || current.busy) {
      return false;
    }
    emit(current.copyWith(busy: true, clearMessage: true));

    try {
      await _writer.renameCategory(id, label: label);
      AppLogger.operation('categories.rename');
      await load();
      return true;
    } on StorageException catch (error) {
      emit(
        current.copyWith(
          busy: false,
          message: error.operation == 'duplicate_label'
              ? 'A category with that name already exists.'
              : 'That category could not be renamed.',
        ),
      );
      return false;
    } on Exception {
      emit(
        current.copyWith(
          busy: false,
          message: 'That category could not be renamed.',
        ),
      );
      return false;
    }
  }

  /// Deletes a category.
  ///
  /// A category that notes still use is **refused** — the schema declares no
  /// foreign keys, so deleting it would leave those notes without a label.
  Future<bool> delete(String id) async {
    final current = state;
    if (current is! CategoriesLoaded || current.busy) {
      return false;
    }
    emit(current.copyWith(busy: true, clearMessage: true));

    try {
      await _writer.deleteCategory(id);
      AppLogger.operation('categories.delete');
      await load();
      return true;
    } on StorageException catch (error) {
      final count = current.noteCounts[id] ?? 0;
      emit(
        current.copyWith(
          busy: false,
          message: error.operation == 'delete_category_in_use'
              ? '$count ${count == 1 ? 'note uses' : 'notes use'} this '
                    'category. Move ${count == 1 ? 'it' : 'them'} first.'
              : 'That category could not be deleted.',
        ),
      );
      return false;
    } on Exception {
      emit(
        current.copyWith(
          busy: false,
          message: 'That category could not be deleted.',
        ),
      );
      return false;
    }
  }

  /// Clears the message the screen is showing.
  void clearMessage() {
    final current = state;
    if (current is CategoriesLoaded && current.message != null) {
      emit(current.copyWith(clearMessage: true));
    }
  }

  /// How many notes each category holds.
  ///
  /// The counts come from the note list rather than a count per category, so
  /// the screen costs one query rather than one per row.
  Future<Map<String, int>> _countNotes() async {
    final counts = <String, int>{};
    final notes = await _repository.list(const NoteQuery(limit: 500));
    for (final note in notes) {
      final categoryId = note.categoryId;
      if (categoryId == null) {
        continue;
      }
      counts[categoryId] = (counts[categoryId] ?? 0) + 1;
    }
    return counts;
  }
}
