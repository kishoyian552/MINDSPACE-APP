import 'package:material_ui/material_ui.dart';

import '../../../design_system/tokens/mindspace_tokens_x.dart';
import '../domain/note.dart';

/// The category picker — a bottom sheet listing the categories.
///
/// It mirrors the app's only other sheet, the sort sheet in
/// `notes_list_screen.dart`: a drag handle, a header, and `ListTile` rows
/// with a check icon for the selection. The same sheet serves the note
/// editor and the notes list, so the two never drift apart.
class CategoryPickerSheet extends StatelessWidget {
  const CategoryPickerSheet({
    super.key,
    required this.categories,
    required this.selectedId,
    this.onSelected,
    this.onCreateNew,
    this.title = 'Choose a category',
  });

  /// The categories to choose from.
  final List<Category> categories;

  /// The category that is currently chosen, or null for none.
  final String? selectedId;

  /// Called with the chosen category's id, or null to clear the category.
  final ValueChanged<String?>? onSelected;

  /// Called when the person asks for a category that does not exist yet.
  final VoidCallback? onCreateNew;

  /// The sheet's header.
  final String title;

  /// The value the sheet returns when the person chooses "No category".
  ///
  /// It is a sentinel rather than null, because null is what a dismissed
  /// sheet returns — and the two mean different things: one clears the
  /// category, the other leaves it alone.
  static const String noCategory = '__none__';

  /// Opens the sheet and returns the chosen category's id.
  ///
  /// It returns [noCategory] for "No category", and null when the sheet is
  /// dismissed without a choice.
  static Future<String?> show(
    BuildContext context, {
    required List<Category> categories,
    required String? selectedId,
    String title = 'Choose a category',
  }) {
    return showModalBottomSheet<String?>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => CategoryPickerSheet(
        categories: categories,
        selectedId: selectedId,
        title: title,
        onSelected: (id) => Navigator.of(sheetContext).pop(id ?? noCategory),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: context.tokens.gutter,
              vertical: context.tokens.tightGap,
            ),
            child: Text(
              title,
              style: context.text.titleSmall?.copyWith(
                color: context.tokens.inkMuted,
                letterSpacing: 0.8,
              ),
            ),
          ),
          ListTile(
            title: const Text('No category'),
            trailing: selectedId == null
                ? Icon(Icons.check, color: context.tokens.accent)
                : null,
            onTap: () => onSelected?.call(null),
          ),
          for (final category in categories)
            ListTile(
              title: Text(category.label),
              trailing: selectedId == category.id
                  ? Icon(Icons.check, color: context.tokens.accent)
                  : null,
              onTap: () => onSelected?.call(category.id),
            ),
          if (onCreateNew != null) ...[
            const Divider(height: 1),
            ListTile(
              leading: Icon(Icons.add, color: context.tokens.accent),
              title: const Text('New category'),
              onTap: onCreateNew,
            ),
          ],
          SizedBox(height: context.tokens.itemGap),
        ],
      ),
    );
  }
}
