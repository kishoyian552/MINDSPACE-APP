import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mindspace/app/composition_root.dart';
import 'package:mindspace/features/notes/data/notes_store.dart';
import 'package:mindspace/features/notes/domain/note_repository.dart';

/// The note flow, exercised on the physical phone.
///
/// Every assertion here reads the real local store — the same SQLite the app
/// uses — so a passing run means the note was written to the device, not to
/// a test double (AD-22).
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await configureDependencies();
  });

  testWidgets('a note created on the device is stored and readable', (
    tester,
  ) async {
    final store = locator<NotesStore>();
    final repository = locator<NoteRepository>();

    // Start from a known state for this id.
    final existing = await repository.list(const NoteQuery(limit: 500));
    for (final note in existing) {
      if (note.id.startsWith('integration-')) {
        await store.delete(note.id);
      }
    }

    final noteId = 'integration-${DateTime.now().millisecondsSinceEpoch}';
    await store.create(
      id: noteId,
      title: 'Integration note',
      body: 'Written on the physical phone.',
      tagLabels: ['ondevice'],
    );

    final read = await repository.byIdAsNote(noteId);
    expect(read, isNotNull);
    expect(read!.title, 'Integration note');
    expect(read.body, 'Written on the physical phone.');
    expect(read.tagLabels, contains('ondevice'));

    final all = await repository.list(const NoteQuery(limit: 500));
    expect(
      all.map((n) => n.id),
      contains(noteId),
      reason: 'the note must appear in the list read from the device store',
    );
  });

  testWidgets('an edit is persisted and the original is replaced', (
    tester,
  ) async {
    final store = locator<NotesStore>();
    final repository = locator<NoteRepository>();

    final noteId = 'integration-edit-${DateTime.now().millisecondsSinceEpoch}';
    await store.create(id: noteId, title: 'Before', body: 'Original body');

    await store.update(noteId, title: 'After', body: 'Edited body');

    final read = await repository.byIdAsNote(noteId);
    expect(read!.title, 'After');
    expect(read.body, 'Edited body');

    await store.delete(noteId);
  });

  testWidgets('a search finds a note by its body text', (tester) async {
    final store = locator<NotesStore>();
    final repository = locator<NoteRepository>();

    final marker = 'zeppelin${DateTime.now().millisecondsSinceEpoch}';
    final noteId = 'integration-search-$marker';
    await store.create(
      id: noteId,
      title: 'Note',
      body: 'Contains $marker here',
    );

    final results = await repository.list(NoteQuery(text: marker));
    expect(results.map((n) => n.id), contains(noteId));

    await store.delete(noteId);
  });

  testWidgets('a delete removes the note from the device store', (
    tester,
  ) async {
    final store = locator<NotesStore>();
    final repository = locator<NoteRepository>();

    final noteId =
        'integration-delete-${DateTime.now().millisecondsSinceEpoch}';
    await store.create(id: noteId, title: 'Temporary', body: 'To be removed');

    expect(await repository.byIdAsNote(noteId), isNotNull);

    await store.delete(noteId);

    expect(await repository.byIdAsNote(noteId), isNull);
  });
}
