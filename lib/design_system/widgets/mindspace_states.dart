import 'package:material_ui/material_ui.dart';

import '../tokens/mindspace_tokens_x.dart';

/// The loading state — a quiet placeholder, not a blocking spinner over
/// content the user can already read.
class MindspaceLoading extends StatelessWidget {
  const MindspaceLoading({super.key, this.label});

  final String? label;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Semantics(
      label: label ?? 'Loading',
      liveRegion: true,
      child: Center(
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: tokens.sectionGap),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 26,
                height: 26,
                child: CircularProgressIndicator(
                  strokeWidth: 2.4,
                  color: tokens.accent,
                ),
              ),
              if (label != null) ...[
                SizedBox(height: tokens.itemGap),
                Text(label!, style: context.text.bodyMedium),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// The empty state — says what is missing and what to do about it.
class MindspaceEmpty extends StatelessWidget {
  const MindspaceEmpty({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.action,
  });

  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Center(
      child: Padding(
        padding: EdgeInsets.all(tokens.gutter),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: tokens.accentSoft,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 30, color: tokens.accent),
            ),
            SizedBox(height: tokens.itemGap),
            Text(
              title,
              style: context.text.titleMedium,
              textAlign: TextAlign.center,
            ),
            if (message != null) ...[
              SizedBox(height: tokens.tightGap),
              Text(
                message!,
                style: context.text.bodyMedium?.copyWith(
                  color: tokens.inkMuted,
                ),
                textAlign: TextAlign.center,
              ),
            ],
            if (action != null) ...[SizedBox(height: tokens.itemGap), action!],
          ],
        ),
      ),
    );
  }
}

/// The error state — names the failure and offers a way forward (AD-18).
class MindspaceError extends StatelessWidget {
  const MindspaceError({
    super.key,
    required this.message,
    this.onRetry,
    this.retryLabel = 'Try again',
  });

  final String message;
  final VoidCallback? onRetry;
  final String retryLabel;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Center(
      child: Padding(
        padding: EdgeInsets.all(tokens.gutter),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline, size: 34, color: tokens.danger),
            SizedBox(height: tokens.itemGap),
            Text(
              message,
              style: context.text.bodyLarge,
              textAlign: TextAlign.center,
            ),
            if (onRetry != null) ...[
              SizedBox(height: tokens.itemGap),
              OutlinedButton(
                onPressed: onRetry,
                style: OutlinedButton.styleFrom(
                  foregroundColor: tokens.accent,
                  minimumSize: Size(64, tokens.minimumTarget),
                  side: BorderSide(color: tokens.accent),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(tokens.radiusMedium),
                  ),
                ),
                child: Text(retryLabel),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
