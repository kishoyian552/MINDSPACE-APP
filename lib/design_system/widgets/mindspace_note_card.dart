import 'package:material_ui/material_ui.dart';

import '../tokens/mindspace_tokens_x.dart';

/// A note rendered as a card.
///
/// The card takes its data as parameters and holds no data of its own, so it
/// can show whatever the local store actually holds — never a placeholder
/// (AD-22).
class MindspaceNoteCard extends StatelessWidget {
  const MindspaceNoteCard({
    super.key,
    required this.title,
    required this.preview,
    required this.modifiedAt,
    this.categoryLabel,
    this.tagLabels = const [],
    this.isPinned = false,
    this.isFavourite = false,
    this.onTap,
  });

  final String title;
  final String preview;
  final DateTime modifiedAt;
  final String? categoryLabel;
  final List<String> tagLabels;
  final bool isPinned;
  final bool isFavourite;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final theme = Theme.of(context);

    return Semantics(
      button: true,
      label: _semanticLabel,
      child: Material(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(tokens.radiusMedium),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(tokens.radiusMedium),
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(tokens.radiusMedium),
              border: Border.all(color: tokens.outline),
            ),
            padding: EdgeInsets.all(tokens.itemGap + 2),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: theme.textTheme.titleMedium,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (isPinned)
                      Padding(
                        padding: EdgeInsets.only(left: tokens.tightGap),
                        child: Icon(
                          Icons.push_pin,
                          size: 15,
                          color: tokens.accent,
                        ),
                      ),
                    if (isFavourite)
                      Padding(
                        padding: EdgeInsets.only(left: tokens.tightGap),
                        child: Icon(
                          Icons.star_rounded,
                          size: 17,
                          color: tokens.warning,
                        ),
                      ),
                  ],
                ),
                SizedBox(height: tokens.tightGap),
                Text(
                  preview,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: tokens.inkMuted,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                SizedBox(height: tokens.itemGap),
                Row(
                  children: [
                    if (categoryLabel != null)
                      Flexible(
                        child: Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: tokens.tightGap + 2,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: tokens.accentSoft,
                            borderRadius: BorderRadius.circular(
                              tokens.radiusSmall,
                            ),
                          ),
                          child: Text(
                            categoryLabel!,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: tokens.ink,
                              fontWeight: FontWeight.w600,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    const Spacer(),
                    Text(
                      _formatDate(modifiedAt),
                      style: theme.textTheme.labelSmall,
                    ),
                  ],
                ),
                if (tagLabels.isNotEmpty) ...[
                  SizedBox(height: tokens.tightGap),
                  Wrap(
                    spacing: tokens.tightGap,
                    runSpacing: tokens.tightGap,
                    children: [
                      for (final tag in tagLabels)
                        Text(
                          '#$tag',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: tokens.accent,
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  String get _semanticLabel {
    final parts = <String>[title, preview];
    if (categoryLabel != null) {
      parts.add(categoryLabel!);
    }
    if (isPinned) {
      parts.add('Pinned');
    }
    if (isFavourite) {
      parts.add('Favourite');
    }
    return parts.join('. ');
  }

  String _formatDate(DateTime value) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(value.year, value.month, value.day);
    final difference = today.difference(day).inDays;

    if (difference == 0) {
      return 'Today';
    }
    if (difference == 1) {
      return 'Yesterday';
    }
    if (difference < 7) {
      return '$difference days ago';
    }
    return '${value.day}/${value.month}/${value.year}';
  }
}
