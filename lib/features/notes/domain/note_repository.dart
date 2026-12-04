import 'note.dart';

/// The query a note list is read with.
///
/// The list surface renders from the same local query the home screen reads
/// from, so the two can never disagree about what is stored (AD-3).
class NoteQuery {
  const NoteQuery({
    this.text = '',
    this.categoryId,
    this.tagIds = const [],
    this.isFavourite = false,
    this.isPinned = false,
    this.isArchived = false,
    this.wasCapturedByVoice = false,
    this.sort = NoteSort.updatedDescending,
    this.limit = 100,
  });

  /// A keyword matched against the title and the body.
  final String text;

  /// When set, only notes in this category are returned.
  final String? categoryId;

  /// When non-empty, only notes carrying all of these tags are returned.
  final List<String> tagIds;

  final bool isFavourite;
  final bool isPinned;
  final bool isArchived;
  final bool wasCapturedByVoice;

  final NoteSort sort;
  final int limit;

  /// Whether any filter beyond the keyword is active.
  bool get hasFilters =>
      categoryId != null ||
      tagIds.isNotEmpty ||
      isFavourite ||
      isPinned ||
      isArchived ||
      wasCapturedByVoice;

  NoteQuery copyWith({
    String? text,
    String? categoryId,
    bool clearCategory = false,
    List<String>? tagIds,
    bool? isFavourite,
    bool? isPinned,
    bool? isArchived,
    bool? wasCapturedByVoice,
    NoteSort? sort,
    int? limit,
  }) {
    return NoteQuery(
      text: text ?? this.text,
      categoryId: clearCategory ? null : (categoryId ?? this.categoryId),
      tagIds: tagIds ?? this.tagIds,
      isFavourite: isFavourite ?? this.isFavourite,
      isPinned: isPinned ?? this.isPinned,
      isArchived: isArchived ?? this.isArchived,
      wasCapturedByVoice: wasCapturedByVoice ?? this.wasCapturedByVoice,
      sort: sort ?? this.sort,
      limit: limit ?? this.limit,
    );
  }
}

/// The order a note list is read in.
enum NoteSort {
  updatedDescending('Recently modified'),
  updatedAscending('Oldest modified'),
  titleAscending('Title A–Z'),
  createdDescending('Recently created');

  const NoteSort(this.label);

  /// The label shown in the sort control.
  final String label;
}

/// A note as a list surface needs to see it: enough to render a card, no
/// more.
class NoteSummary {
  const NoteSummary({
    required this.id,
    required this.title,
    required this.preview,
    required this.modifiedAt,
    this.categoryId,
    this.categoryLabel,
    this.tagLabels = const [],
    this.isPinned = false,
    this.isFavourite = false,
    this.isArchived = false,
  });

  final String id;
  final String title;
  final String preview;
  final DateTime modifiedAt;

  /// The category's id, so a card can start a category filter.
  final String? categoryId;

  /// The category's label, for display.
  final String? categoryLabel;
  final List<String> tagLabels;
  final bool isPinned;
  final bool isFavourite;
  final bool isArchived;
}

/// The counts the home screen's tiles show.
class HomeCounts {
  const HomeCounts({
    required this.all,
    required this.saved,
    required this.recentlyCaptured,
    required this.categories,
  });

  const HomeCounts.empty()
    : all = 0,
      saved = 0,
      recentlyCaptured = 0,
      categories = 0;

  final int all;
  final int saved;
  final int recentlyCaptured;
  final int categories;
}

/// What the notes epic can read.
abstract interface class NoteRepository {
  /// The notes matching [query], read from the local store.
  Future<List<NoteSummary>> list(NoteQuery query);

  /// The note with [id], or null when there is no such note.
  Future<Note?> byIdAsNote(String id);

  /// The categories in the local store.
  Future<List<Category>> categories();

  /// The tags in the local store.
  Future<List<Tag>> tags();

  /// The counts shown on the home tiles.
  Future<HomeCounts> counts();
}

/// What the notes epic can write.
///
/// Every method here writes the entity and enqueues its outbox entry in one
/// transaction (AD-4). No implementation may write without enqueueing, or
/// enqueue without writing.
abstract interface class NoteWriter {
  /// Creates a note and enqueues its outbox entry.
  ///
  /// The id is minted on the device when [id] is not supplied (AD-11).
  Future<Note> create({
    required String title,
    required String body,
    String? id,
    String? categoryId,
    List<String> tagLabels = const [],
    bool wasCapturedByVoice = false,
  });

  /// Updates a note and enqueues its outbox entry.
  Future<Note> update(
    String id, {
    String? title,
    String? body,
    String? categoryId,
    bool clearCategory = false,
    List<String>? tagLabels,
  });

  /// Deletes a note and enqueues a tombstone carrying the note id and the
  /// delete timestamp (AD-4).
  Future<void> delete(String id);

  /// Sets or clears the favourite flag.
  Future<Note> setFavourite(String id, bool isFavourite);

  /// Sets or clears the pinned flag.
  Future<Note> setPinned(String id, bool isPinned);

  /// Sets or clears the archived flag.
  Future<Note> setArchived(String id, bool isArchived);
}
