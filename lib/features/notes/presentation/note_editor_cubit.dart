import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/errors/mindspace_exception.dart';
import '../../../core/logging/app_logger.dart';
import '../domain/category_writer.dart';
import '../domain/create_note.dart';
import '../domain/note.dart';
import '../domain/note_repository.dart';

/// The note editor's state — a sealed hierarchy with exhaustive switches
/// (AD-6).
sealed class NoteEditorState {
  const NoteEditorState({this.categories = const [], this.tags = const []});

  /// The categories the picker offers.
  ///
  /// It is on the base class so every state carries it — the screen reads it
  /// without having to know which state it is looking at.
  final List<Category> categories;

  /// The tags the picker offers.
  final List<Tag> tags;
}

/// The editor is empty and ready for a new note.
final class NoteEditorReady extends NoteEditorState {
  const NoteEditorReady({this.saving = false, super.categories, super.tags});

  final bool saving;
}

/// The editor is showing an existing note.
final class NoteEditorLoaded extends NoteEditorState {
  const NoteEditorLoaded({
    required this.note,
    this.saving = false,
    super.categories,
    super.tags,
  });

  final Note note;
  final bool saving;

  NoteEditorLoaded copyWith({
    Note? note,
    bool? saving,
    List<Category>? categories,
    List<Tag>? tags,
  }) {
    return NoteEditorLoaded(
      note: note ?? this.note,
      saving: saving ?? this.saving,
      categories: categories ?? this.categories,
      tags: tags ?? this.tags,
    );
  }
}

/// The save failed. The failure is named, never swallowed (AD-18).
final class NoteEditorFailure extends NoteEditorState {
  const NoteEditorFailure({required this.message});

  final String message;
}

/// Writes notes through the ordinary note path (AD-12).
///
/// A note typed here, a voice transcript saved later and an approved AI
/// proposal all go through the same create-note use case, so every note
/// write produces exactly one outbox entry.
class NoteEditorCubit extends Cubit<NoteEditorState> {
  NoteEditorCubit({
    required this._createNote,
    required this._writer,
    required this._repository,
    required this._categoryWriter,
  }) : super(const NoteEditorReady());

  /// The ordinary create-note use case (AD-12).
  final CreateNote _createNote;

  /// The write port for flags and updates.
  final NoteWriter _writer;

  /// The read port.
  final NoteRepository _repository;

  /// The write port for categories and tags.
  final CategoryWriter _categoryWriter;

  /// Prepares the editor — loads [id] when one is given, or opens an empty
  /// editor for a new note.
  Future<void> load(String? id) async {
    if (id == null || id.isEmpty) {
      emit(
        NoteEditorReady(categories: await _categories(), tags: await _tags()),
      );
      return;
    }
    await open(id);
  }

  /// Loads an existing note for editing.
  Future<void> open(String id) async {
    try {
      final note = await _repository.byIdAsNote(id);
      if (note == null) {
        emit(const NoteEditorFailure(message: 'That note no longer exists.'));
        return;
      }
      emit(
        NoteEditorLoaded(
          note: note,
          categories: await _categories(),
          tags: await _tags(),
        ),
      );
    } on Exception {
      emit(const NoteEditorFailure(message: 'That note could not be opened.'));
    }
  }

  /// Creates a tag and adds it to the picker's list.
  ///
  /// It returns the created tag, or null when the label could not be
  /// created — a duplicate label, or an empty one.
  Future<Tag?> createTag(String label) async {
    try {
      final tag = await _categoryWriter.createTag(label: label);
      final current = state;
      emit(switch (current) {
        NoteEditorLoaded() => current.copyWith(tags: [...current.tags, tag]),
        _ => NoteEditorReady(
          categories: current.categories,
          tags: [...current.tags, tag],
        ),
      });
      return tag;
    } on Exception {
      AppLogger.error('notes.create_tag');
      return null;
    }
  }

  /// The categories the picker offers.
  ///
  /// A failure here leaves the picker empty rather than failing the whole
  /// editor — the note can still be written without a category.
  Future<List<Category>> _categories() async {
    try {
      return await _repository.categories();
    } on Exception {
      return const [];
    }
  }

  /// The tags the picker offers.
  Future<List<Tag>> _tags() async {
    try {
      return await _repository.tags();
    } on Exception {
      return const [];
    }
  }

  /// Saves the editor's content — a new note, or the loaded one.
  ///
  /// The id is minted on the device when the note is new (AD-11), and is
  /// kept when the note already exists, so an edit never changes a note's
  /// identity.
  Future<bool> save({
    required String title,
    required String body,
    String? categoryId,
    bool clearCategory = false,
    List<String> tagLabels = const [],
  }) async {
    final current = state;
    emit(switch (current) {
      NoteEditorLoaded() => current.copyWith(saving: true),
      _ => const NoteEditorReady(saving: true),
    });

    try {
      final trimmedTitle = title.trim();
      final trimmedBody = body.trim();

      if (trimmedTitle.isEmpty && trimmedBody.isEmpty) {
        emit(switch (current) {
          NoteEditorLoaded() => current.copyWith(saving: false),
          _ => const NoteEditorReady(),
        });
        return false;
      }

      switch (current) {
        case NoteEditorLoaded(:final note):
          await _writer.update(
            note.id,
            title: trimmedTitle,
            body: trimmedBody,
            categoryId: categoryId,
            clearCategory: clearCategory,
            tagLabels: tagLabels,
          );
          await open(note.id);
          AppLogger.operation('notes.update');
          return true;
        case NoteEditorReady():
        case NoteEditorFailure():
          await _createNote(
            title: trimmedTitle.isEmpty ? 'Untitled note' : trimmedTitle,
            body: trimmedBody,
            categoryId: categoryId,
            tagLabels: tagLabels,
          );
          AppLogger.operation('notes.create');
          return true;
      }
    } on StorageException {
      emit(const NoteEditorFailure(message: 'The note could not be saved.'));
      return false;
    } on Exception {
      emit(const NoteEditorFailure(message: 'Something went wrong saving.'));
      return false;
    }
  }

  /// Deletes the loaded note and enqueues its tombstone.
  Future<bool> delete() async {
    final current = state;
    if (current is! NoteEditorLoaded) {
      return false;
    }

    try {
      await _writer.delete(current.note.id);
      AppLogger.operation('notes.delete');
      emit(const NoteEditorReady());
      return true;
    } on StorageException {
      emit(const NoteEditorFailure(message: 'The note could not be deleted.'));
      return false;
    } on Exception {
      emit(const NoteEditorFailure(message: 'Something went wrong deleting.'));
      return false;
    }
  }

  /// Toggles the favourite flag.
  Future<void> toggleFavourite() async {
    final current = state;
    if (current is! NoteEditorLoaded) {
      return;
    }
    await _applyFlag(
      current.note.id,
      current.note.isFavourite,
      (id, value) => _writer.setFavourite(id, value),
    );
  }

  /// Toggles the pinned flag.
  Future<void> togglePinned() async {
    final current = state;
    if (current is! NoteEditorLoaded) {
      return;
    }
    await _applyFlag(
      current.note.id,
      current.note.isPinned,
      (id, value) => _writer.setPinned(id, value),
    );
  }

  /// Toggles the archived flag.
  Future<void> toggleArchived() async {
    final current = state;
    if (current is! NoteEditorLoaded) {
      return;
    }
    await _applyFlag(
      current.note.id,
      current.note.isArchived,
      (id, value) => _writer.setArchived(id, value),
    );
  }

  Future<void> _applyFlag(
    String id,
    bool current,
    Future<Note> Function(String id, bool value) write,
  ) async {
    try {
      await write(id, !current);
      await open(id);
    } on Exception {
      emit(const NoteEditorFailure(message: 'That change could not be saved.'));
    }
  }
}
