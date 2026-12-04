/// The domain of the notes epic.
///
/// Pure Dart — it imports no Flutter and no data-layer package (AD-2). It
/// declares the entities the notes epic owns and nothing about how they are
/// stored.
///
/// `Note`, `Category` and `Tag` are the shared domain types of the app: they
/// are declared once here, in the owning feature's `domain/`, and imported by
/// every other feature that needs them (spine Consistency Conventions). No
/// feature declares its own copy.
library;

/// A note.
///
/// The id is a device-generated UUIDv7 and is identical on device and in the
/// cloud (AD-11). Timestamps are UTC.
class Note {
  const Note({
    required this.id,
    required this.title,
    required this.body,
    required this.createdAt,
    required this.updatedAt,
    this.categoryId,
    this.categoryLabel,
    this.tagLabels = const [],
    this.isFavourite = false,
    this.isPinned = false,
    this.isArchived = false,
    this.wasCapturedByVoice = false,
  });

  final String id;
  final String title;
  final String body;
  final String? categoryId;
  final String? categoryLabel;
  final List<String> tagLabels;
  final bool isFavourite;
  final bool isPinned;
  final bool isArchived;
  final bool wasCapturedByVoice;
  final DateTime createdAt;
  final DateTime updatedAt;

  Note copyWith({
    String? title,
    String? body,
    String? categoryId,
    bool clearCategory = false,
    List<String>? tagLabels,
    bool? isFavourite,
    bool? isPinned,
    bool? isArchived,
    bool? wasCapturedByVoice,
    DateTime? updatedAt,
  }) {
    return Note(
      id: id,
      title: title ?? this.title,
      body: body ?? this.body,
      categoryId: clearCategory ? null : (categoryId ?? this.categoryId),
      categoryLabel: clearCategory ? null : categoryLabel,
      tagLabels: tagLabels ?? this.tagLabels,
      isFavourite: isFavourite ?? this.isFavourite,
      isPinned: isPinned ?? this.isPinned,
      isArchived: isArchived ?? this.isArchived,
      wasCapturedByVoice: wasCapturedByVoice ?? this.wasCapturedByVoice,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

/// A category. Owned by the notes epic (AD-5).
class Category {
  const Category({
    required this.id,
    required this.label,
    required this.createdAt,
  });

  final String id;
  final String label;
  final DateTime createdAt;
}

/// A tag. Owned by the notes epic (AD-5).
class Tag {
  const Tag({required this.id, required this.label, required this.createdAt});

  final String id;
  final String label;
  final DateTime createdAt;
}
