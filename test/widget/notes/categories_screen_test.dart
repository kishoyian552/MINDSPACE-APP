import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mindspace/core/errors/mindspace_exception.dart';
import 'package:mindspace/design_system/theme/mindspace_theme.dart';
import 'package:mindspace/features/notes/domain/category_writer.dart';
import 'package:mindspace/features/notes/domain/note.dart';
import 'package:mindspace/features/notes/domain/note_repository.dart';
import 'package:mindspace/features/notes/presentation/categories_screen.dart';

/// A fake repository holding the categories and notes the test controls.
class FakeNoteRepository implements NoteRepository {
  FakeNoteRepository({this.knownCategories = const [], this.notes = const []});

  /// The categories the screen lists.
  final List<Category> knownCategories;

  /// The notes the screen counts.
  final List<NoteSummary> notes;

  @override
  Future<List<NoteSummary>> list(NoteQuery query) async => notes;

  @override
  Future<Note?> byIdAsNote(String id) async => null;

  @override
  Future<List<Category>> categories() async => knownCategories;

  @override
  Future<List<Tag>> tags() async => const [];

  @override
  Future<HomeCounts> counts() async => const HomeCounts.empty();
}

/// A category writer that records what it was asked to do.
class FakeCategoryWriter implements CategoryWriter {
  /// The categories that were created.
  final created = <String>[];

  /// The categories that were deleted.
  final deleted = <String>[];

  /// When set, creating a category fails with this operation.
  String? failCreateWith;

  /// When set, deleting a category fails with this operation.
  String? failDeleteWith;

  @override
  Future<Category> createCategory({required String label, String? id}) async {
    final operation = failCreateWith;
    if (operation != null) {
      throw StorageException(operation: operation);
    }
    created.add(label);
    return Category(
      id: id ?? 'cat-${created.length}',
      label: label,
      createdAt: DateTime.utc(2026, 11, 30),
    );
  }

  @override
  Future<Category> renameCategory(String id, {required String label}) async {
    throw UnimplementedError();
  }

  @override
  Future<void> deleteCategory(String id) async {
    final operation = failDeleteWith;
    if (operation != null) {
      throw StorageException(operation: operation);
    }
    deleted.add(id);
  }

  @override
  Future<Tag> createTag({required String label, String? id}) async {
    throw UnimplementedError();
  }
}

/// A fixed moment for the fixtures.
final DateTime _createdAt = DateTime.utc(2026, 11, 30);

/// The categories the screen lists in these tests.
final List<Category> _categories = [
  Category(id: 'cat-1', label: 'Work', createdAt: _createdAt),
  Category(id: 'cat-2', label: 'Home', createdAt: _createdAt),
];

/// A summary that carries a category.
NoteSummary _summary(String id, String title, String? categoryId) {
  return NoteSummary(
    id: id,
    title: title,
    preview: 'A preview',
    modifiedAt: _createdAt,
    categoryId: categoryId,
    categoryLabel: categoryId == null ? null : 'Work',
  );
}

void main() {
  group('the categories screen', () {
    late FakeNoteRepository repository;
    late FakeCategoryWriter writer;

    setUp(() {
      repository = FakeNoteRepository(
        knownCategories: _categories,
        notes: [
          _summary('note-1', 'A work note', 'cat-1'),
          _summary('note-2', 'Another work note', 'cat-1'),
          _summary('note-3', 'A home note', 'cat-2'),
          _summary('note-4', 'No category', null),
        ],
      );
      writer = FakeCategoryWriter();
    });

    Widget host(Widget child) {
      return MaterialApp(
        theme: MindspaceTheme.light(),
        home: MultiRepositoryProvider(
          providers: [
            RepositoryProvider<NoteRepository>.value(value: repository),
            RepositoryProvider<CategoryWriter>.value(value: writer),
          ],
          child: child,
        ),
      );
    }

    testWidgets('lists the categories with their note counts', (tester) async {
      await tester.pumpWidget(host(const CategoriesScreen()));
      await tester.pumpAndSettle();

      expect(find.text('Work'), findsOneWidget);
      expect(find.text('Home'), findsOneWidget);

      // "Work" holds two of the four notes.
      expect(find.text('2'), findsOneWidget);
      expect(find.text('1'), findsOneWidget);
    });

    testWidgets('says so when there are no categories', (tester) async {
      repository = FakeNoteRepository();

      await tester.pumpWidget(host(const CategoriesScreen()));
      await tester.pumpAndSettle();

      expect(find.text('No categories yet'), findsOneWidget);
    });

    testWidgets('creating a category goes through the store', (tester) async {
      await tester.pumpWidget(host(const CategoriesScreen()));
      await tester.pumpAndSettle();

      await tester.tap(find.text('New category'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'Projects');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(writer.created, ['Projects']);
    });

    testWidgets('a duplicate category is refused with a reason', (
      tester,
    ) async {
      writer.failCreateWith = 'duplicate_label';

      await tester.pumpWidget(host(const CategoriesScreen()));
      await tester.pumpAndSettle();

      await tester.tap(find.text('New category'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'Work');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      // The refusal is named, never swallowed (AD-18).
      expect(
        find.text('A category with that name already exists.'),
        findsOneWidget,
      );
    });

    testWidgets(
      'deleting a category that notes use is refused with the count',
      (tester) async {
        writer.failDeleteWith = 'delete_category_in_use';

        await tester.pumpWidget(host(const CategoriesScreen()));
        await tester.pumpAndSettle();

        await tester.tap(find.byTooltip('Category actions').first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Delete'));
        await tester.pumpAndSettle();

        // "Work" holds two notes, so the person is told exactly that.
        expect(
          find.text('2 notes use this category. Move them first.'),
          findsOneWidget,
        );
      },
    );

    testWidgets('deleting an unused category goes through the store', (
      tester,
    ) async {
      await tester.pumpWidget(host(const CategoriesScreen()));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Category actions').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();

      // "Home" holds one note, so the delete goes through.
      expect(writer.deleted, ['cat-2']);
    });
  });
}
