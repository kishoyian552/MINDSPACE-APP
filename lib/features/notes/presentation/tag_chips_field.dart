import 'package:material_ui/material_ui.dart';

import '../../../design_system/tokens/mindspace_tokens_x.dart';
import '../domain/note.dart';

/// The tag field — the tags a note carries, as chips, plus a way to add one.
///
/// The chips are the note's tags. The input below them types a **new** tag:
/// it is added to the chip row and the note's tag list, and it is created
/// deliberately through the store, so its id is a device-generated UUIDv7
/// rather than a slug (a slug collides on case and collapses every
/// non-Latin label onto the same empty id).
class TagChipsField extends StatefulWidget {
  const TagChipsField({
    super.key,
    required this.tags,
    required this.selectedLabels,
    required this.onToggle,
    required this.onCreate,
    this.label = 'Tags',
    this.hintText = 'Add a tag',
  });

  /// The tags the picker offers.
  final List<Tag> tags;

  /// The labels of the tags the note carries.
  final List<String> selectedLabels;

  /// Called when a chip is tapped — to add the tag or to remove it.
  final ValueChanged<Tag> onToggle;

  /// Called with a new tag's label. It returns the created tag, or null when
  /// the label could not be created.
  final Future<Tag?> Function(String label) onCreate;

  /// The field's label.
  final String label;

  /// The input's hint.
  final String hintText;

  @override
  State<TagChipsField> createState() => _TagChipsFieldState();
}

class _TagChipsFieldState extends State<TagChipsField> {
  final TextEditingController _controller = TextEditingController();
  bool _isAdding = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final selected = widget.selectedLabels.toSet();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.sell_outlined, size: 20, color: tokens.inkMuted),
            SizedBox(width: tokens.tightGap),
            Text(widget.label, style: context.text.titleSmall),
          ],
        ),
        SizedBox(height: tokens.tightGap),
        if (widget.tags.isEmpty && selected.isEmpty)
          Text(
            'No tags yet. Add one below.',
            style: context.text.bodySmall?.copyWith(color: tokens.inkMuted),
          ),
        if (widget.tags.isNotEmpty || selected.isNotEmpty)
          Wrap(
            spacing: tokens.tightGap,
            runSpacing: tokens.tightGap,
            children: [
              for (final tag in widget.tags)
                FilterChip(
                  label: Text(tag.label),
                  selected: selected.contains(tag.label),
                  onSelected: (_) => widget.onToggle(tag),
                ),
            ],
          ),
        SizedBox(height: tokens.tightGap),
        TextField(
          controller: _controller,
          enabled: !_isAdding,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _add(),
          decoration: InputDecoration(
            hintText: widget.hintText,
            prefixIcon: const Icon(Icons.add),
            suffixIcon: IconButton(
              icon: const Icon(Icons.check),
              tooltip: 'Add this tag',
              onPressed: _isAdding ? null : _add,
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _add() async {
    final label = _controller.text.trim();
    if (label.isEmpty || _isAdding) {
      return;
    }

    setState(() => _isAdding = true);
    final created = await widget.onCreate(label);
    if (!mounted) {
      return;
    }
    setState(() => _isAdding = false);

    if (created != null) {
      _controller.clear();
      widget.onToggle(created);
    }
  }
}
