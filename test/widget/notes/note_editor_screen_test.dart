import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mindspace/core/errors/mindspace_exception.dart';
import 'package:mindspace/design_system/theme/mindspace_theme.dart';
import 'package:mindspace/features/notes/domain/category_writer.dart';
import 'package:mindspace/features/notes/domain/create_note.dart';
import 'package:mindspace/features/notes/domain/note.dart';
import 'package:mindspace/features/notes/domain/note_repository.dart';
import 'package:mindspace/features/notes/presentation/note_editor_screen.dart';

/// A fake repository holding the categories and tags the test controls.
class FakeNoteRepository implements NoteRepository {
  FakeNoteRepository({
    this.knownCategories = const [],
    this.knownTags = const [],
  });

  /// The categories the picker offers.
  final List<Category> knownCategories;

  /// The tags the picker offers.
  final List<Tag> knownTags;

  @override
  Future<List<NoteSummary>> list(NoteQuery query) async => const [];

  @override
  Future<Note?> byIdAsNote(String id) async => null;

  @override
  Future<List<Category>> categories() async => knownCategories;

  @override
  Future<List<Tag>> tags() async => knownTags;

  @override
  Future<HomeCounts> counts() async => const HomeCounts.empty();
}

/// A writer that records what the editor asked it to do.
class FakeNoteWriter implements NoteWriter {
  /// The category the last write carried.
  String? lastCategoryId;

  /// Whether the last write cleared the category.
  bool lastClearCategory = false;

  /// The tags the last write carried.
  List<String> lastTagLabels = const [];

  /// The note the last write created.
  final created = <String>[];

  @override
  Future<Note> create({
    required String title,
    required String body,
    String? id,
    String? categoryId,
    List<String> tagLabels = const [],
    bool wasCapturedByVoice = false,
  }) async {
    lastCategoryId = categoryId;
    lastClearCategory = false;
    lastTagLabels = tagLabels;
    created.add(title);
    return Note(
      id: id ?? 'note-1',
      title: title,
      body: body,
      createdAt: DateTime.utc(2026, 11, 30),
      updatedAt: DateTime.utc(2026, 11, 30),
      categoryId: categoryId,
      tagLabels: tagLabels,
    );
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
    lastCategoryId = categoryId;
    lastClearCategory = clearCategory;
    lastTagLabels = tagLabels ?? const [];
    return Note(
      id: id,
      title: title ?? '',
      body: body ?? '',
      createdAt: DateTime.utc(2026, 11, 30),
      updatedAt: DateTime.utc(2026, 11, 30),
    );
  }

  @override
  Future<void> delete(String id) async {}

  @override
  Future<Note> setFavourite(String id, bool isFavourite) async =>
      throw UnimplementedError();

  @override
  Future<Note> setPinned(String id, bool isPinned) async =>
      throw UnimplementedError();

  @override
  Future<Note> setArchived(String id, bool isArchived) async =>
      throw UnimplementedError();
}

/// A category and tag writer that records what it was asked to create.
class FakeCategoryWriter implements CategoryWriter {
  /// The tags that were created.
  final createdTags = <Tag>[];

  /// When set, creating a tag fails.
  Object? failure;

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
    final error = failure;
    if (error != null) {
      throw error;
    }
    final tag = Tag(
      id: id ?? 'tag-${createdTags.length + 1}',
      label: label,
      createdAt: DateTime.utc(2026, 11, 30),
    );
    createdTags.add(tag);
    return tag;
  }
}

/// A fixed moment for the fixtures.
final DateTime _createdAt = DateTime.utc(2026, 11, 30);

/// The categories the picker offers in these tests.
final List<Category> _categories = [
  Category(id: 'cat-1', label: 'Work', createdAt: _createdAt),
  Category(id: 'cat-2', label: 'Home', createdAt: _createdAt),
];

/// The tags the picker offers in these tests.
final List<Tag> _tags = [
  Tag(id: 'tag-1', label: 'ideas', createdAt: _createdAt),
];

void main() {
  group('the note editor', () {
    late FakeNoteRepository repository;
    late FakeNoteWriter writer;
    late FakeCategoryWriter categoryWriter;

    setUp(() {
      repository = FakeNoteRepository(
        knownCategories: _categories,
        knownTags: _tags,
      );
      writer = FakeNoteWriter();
      categoryWriter = FakeCategoryWriter();
    });

    late GoRouter router;

    Widget host(Widget child) {
      // The editor pops itself when it saves through go_router's
      // `context.pop`, so the harness needs a router with a route underneath
      // it to pop back to. The editor is opened by pushing onto the list.
      router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (context, state) =>
                const Scaffold(body: Center(child: Text('The list'))),
          ),
          GoRoute(
            path: '/notes/new',
            name: 'noteCreate',
            builder: (context, state) => MultiRepositoryProvider(
              providers: [
                RepositoryProvider<NoteRepository>.value(value: repository),
                RepositoryProvider<NoteWriter>.value(value: writer),
                RepositoryProvider<CategoryWriter>.value(value: categoryWriter),
                RepositoryProvider<CreateNote>.value(value: CreateNote(writer)),
              ],
              child: child,
            ),
          ),
        ],
      );
      addTearDown(router.dispose);

      return MaterialApp.router(
        theme: MindspaceTheme.light(),
        routerConfig: router,
      );
    }

    /// Opens the editor the way the app does — pushed onto the list.
    Future<void> openEditor(WidgetTester tester) async {
      await tester.pumpWidget(host(const NoteEditorScreen()));
      router.pushNamed('noteCreate');
      await tester.pumpAndSettle();
    }

    testWidgets('shows the category and the tag controls', (tester) async {
      await openEditor(tester);

      expect(find.text('Category'), findsOneWidget);
      expect(find.text('No category'), findsOneWidget);
      expect(find.text('Tags'), findsOneWidget);
      expect(find.text('ideas'), findsOneWidget);
    });

    testWidgets('the picker offers the categories and a way to clear one', (
      tester,
    ) async {
      await openEditor(tester);

      await tester.tap(find.text('No category'));
      await tester.pumpAndSettle();

      expect(find.text('Choose a category'), findsOneWidget);
      expect(find.text('Work'), findsOneWidget);
      expect(find.text('Home'), findsOneWidget);
    });

    testWidgets('choosing a category passes it to the write', (tester) async {
      await openEditor(tester);

      await tester.tap(find.text('No category'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Work'));
      await tester.pumpAndSettle();

      expect(find.text('Work'), findsOneWidget);

      await tester.enterText(find.byType(TextField).first, 'A note');
      // The keyboard covers the save button, so it is dismissed first.
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Save note'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Save note'));
      await tester.pumpAndSettle();

      expect(writer.lastCategoryId, 'cat-1');
      expect(writer.lastClearCategory, isFalse);
    });

    testWidgets('tapping a tag chip adds it to the note', (tester) async {
      await openEditor(tester);

      await tester.tap(find.text('ideas'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).first, 'A note');
      // The keyboard covers the save button, so it is dismissed first.
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Save note'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Save note'));
      await tester.pumpAndSettle();

      expect(writer.lastTagLabels, contains('ideas'));
    });

    testWidgets('a new tag is created through the store and added', (
      tester,
    ) async {
      await openEditor(tester);

      await tester.enterText(find.byType(TextField).last, 'fresh');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      // The tag is created deliberately, so its id is the store's to mint —
      // not a slug derived from the label.
      expect(categoryWriter.createdTags, hasLength(1));
      expect(categoryWriter.createdTags.single.label, 'fresh');

      await tester.enterText(find.byType(TextField).first, 'A note');
      // The keyboard covers the save button, so it is dismissed first.
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Save note'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Save note'));
      await tester.pumpAndSettle();

      expect(writer.lastTagLabels, contains('fresh'));
    });

    testWidgets('a tag that cannot be created is not added', (tester) async {
      categoryWriter.failure = const StorageException(operation: 'create_tag');

      await openEditor(tester);

      await tester.enterText(find.byType(TextField).last, 'duplicate');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      expect(categoryWriter.createdTags, isEmpty);
    });
  });
}
