import 'note.dart';
import 'note_repository.dart';
import 'uuid_v7.dart';

/// The ordinary create-note use case (AD-12).
///
/// This is the single path a note is created through, whoever asks for it:
/// the user typing a note, the voice epic saving a confirmed transcript
/// (AD-12), and the AI epic applying an approved proposal (AD-29). There is
/// no second creation path, so every note write produces exactly one outbox
/// entry and no note is ever created without one.
class CreateNote {
  const CreateNote(this._writer);

  final NoteWriter _writer;

  /// Creates a note and returns it.
  ///
  /// The id is minted on the device — a UUIDv7 — when the caller does not
  /// supply one (AD-11). A caller that supplies an id (a voice transcript
  /// resuming a draft, or a proposal approval keyed on an existing note)
  /// keeps that id, so the id space stays device-owned and never reassigned.
  Future<Note> call({
    required String title,
    required String body,
    String? id,
    String? categoryId,
    List<String> tagLabels = const [],
    bool wasCapturedByVoice = false,
  }) {
    return _writer.create(
      title: title,
      body: body,
      id: id ?? UuidV7.mint(),
      categoryId: categoryId,
      tagLabels: tagLabels,
      wasCapturedByVoice: wasCapturedByVoice,
    );
  }
}
