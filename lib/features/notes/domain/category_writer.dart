import 'note.dart';

/// The category and tag management port.
///
/// Categories and tags are **device-local**. The outbox is note-keyed — a
/// note's `categoryId` reference rides along on the note write and reaches
/// the cloud — but a category row's own existence, rename and deletion have
/// no note id and no remote table to land in. Building category-row sync is
/// a separate piece of work, not a detail, and this port does not pretend
/// otherwise.
///
/// Pure Dart: the domain layer imports only `package:mindspace/core/` and
/// the Dart SDK (AD-2).
abstract interface class CategoryWriter {
  /// Creates a category and returns it.
  ///
  /// The id is minted on the device — a UUIDv7 — when the caller does not
  /// supply one (AD-11). A slug would not do: it collides on case and
  /// collapses every non-Latin label to the same empty id.
  ///
  /// Throws [StorageException] when a category with the same label already
  /// exists. The labels are unique, so the picker can tell two categories
  /// apart.
  Future<Category> createCategory({required String label, String? id});

  /// Renames a category.
  ///
  /// Throws [StorageException] when a category with the same label already
  /// exists.
  Future<Category> renameCategory(String id, {required String label});

  /// Deletes a category.
  ///
  /// Throws [StorageException] when a note still carries the category. The
  /// schema declares no foreign keys, so deleting a category that notes point
  /// at would leave them without a label — the note would silently lose its
  /// category. The person is told how many notes use it and moves them first.
  Future<void> deleteCategory(String id);

  /// Creates a tag and returns it.
  ///
  /// The id is a UUIDv7, not a slug, for the reason [createCategory] gives.
  /// A tag's label is unique in the same way a category's is.
  ///
  /// Throws [StorageException] when a tag with the same label already
  /// exists.
  Future<Tag> createTag({required String label, String? id});
}
