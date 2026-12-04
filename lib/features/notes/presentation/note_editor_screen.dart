import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../design_system/tokens/mindspace_tokens_x.dart';
import '../../../design_system/widgets/mindspace_states.dart';
import '../domain/category_writer.dart';
import '../domain/create_note.dart';
import '../domain/note.dart';
import '../domain/note_repository.dart';
import 'category_picker_sheet.dart';
import 'note_editor_cubit.dart';
import 'tag_chips_field.dart';

/// The note editor — writes a new note, or edits an existing one.
///
/// The save goes through the ordinary create-note or update-note path, so it
/// produces exactly one outbox entry (AD-12, AD-29).
class NoteEditorScreen extends StatelessWidget {
  const NoteEditorScreen({super.key, this.noteId});

  /// The note to edit, or null to write a new one.
  final String? noteId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => NoteEditorCubit(
        createNote: context.read<CreateNote>(),
        writer: context.read<NoteWriter>(),
        repository: context.read<NoteRepository>(),
        categoryWriter: context.read<CategoryWriter>(),
      )..load(noteId),
      child: const _NoteEditorView(),
    );
  }
}

class _NoteEditorView extends StatefulWidget {
  const _NoteEditorView();

  @override
  State<_NoteEditorView> createState() => _NoteEditorViewState();
}

class _NoteEditorViewState extends State<_NoteEditorView> {
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _bodyController = TextEditingController();

  bool _prefilled = false;

  /// The category the note carries, or null for none.
  String? _selectedCategoryId;

  /// The label of the chosen category, for display.
  String? _selectedCategoryLabel;

  /// True when the person has cleared the category that was there.
  ///
  /// The store's `clearCategory` sentinel is how "no category" is told apart
  /// from "leave the category alone", so the screen has to remember which
  /// one the person meant.
  bool _categoryCleared = false;

  /// The labels of the tags the note carries.
  final List<String> _selectedTagLabels = [];

  @override
  void dispose() {
    _titleController.dispose();
    _bodyController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final cubit = context.read<NoteEditorCubit>();

    return BlocConsumer<NoteEditorCubit, NoteEditorState>(
      listener: (context, state) {
        if (state is NoteEditorLoaded && !_prefilled) {
          _prefilled = true;
          _titleController.text = state.note.title;
          _bodyController.text = state.note.body;
          _selectedCategoryId = state.note.categoryId;
          _selectedCategoryLabel = state.note.categoryLabel;
          _selectedTagLabels
            ..clear()
            ..addAll(state.note.tagLabels);
        }
        if (state is NoteEditorFailure) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(state.message)));
        }
      },
      builder: (context, state) {
        final isSaving = switch (state) {
          NoteEditorLoaded(:final saving) => saving,
          NoteEditorReady(:final saving) => saving,
          _ => false,
        };

        return Scaffold(
          appBar: AppBar(
            title: Text(switch (state) {
              NoteEditorLoaded() => 'Edit note',
              _ => 'New note',
            }),
            actions: [
              if (state is NoteEditorLoaded)
                PopupMenuButton<String>(
                  onSelected: (value) => _onMenu(context, cubit, value),
                  itemBuilder: (context) => [
                    PopupMenuItem(
                      value: 'favourite',
                      child: Text(
                        state.note.isFavourite ? 'Remove from saved' : 'Save',
                      ),
                    ),
                    PopupMenuItem(
                      value: 'pin',
                      child: Text(state.note.isPinned ? 'Unpin' : 'Pin to top'),
                    ),
                    PopupMenuItem(
                      value: 'archive',
                      child: Text(
                        state.note.isArchived ? 'Unarchive' : 'Archive',
                      ),
                    ),
                    PopupMenuItem(
                      value: 'delete',
                      child: Text(
                        'Delete',
                        style: TextStyle(color: tokens.danger),
                      ),
                    ),
                  ],
                  tooltip: 'Note actions',
                ),
              SizedBox(width: tokens.tightGap),
            ],
          ),
          body: SafeArea(
            child:
                state is NoteEditorFailure &&
                    state.message == 'That note no longer exists.'
                ? const MindspaceEmpty(
                    icon: Icons.note_alt_outlined,
                    title: 'Note not found',
                    message: 'That note is no longer in your library.',
                  )
                : ListView(
                    padding: EdgeInsets.symmetric(
                      horizontal: tokens.gutter,
                      vertical: tokens.itemGap,
                    ),
                    children: [
                      TextField(
                        controller: _titleController,
                        textCapitalization: TextCapitalization.sentences,
                        style: context.text.headlineSmall,
                        decoration: const InputDecoration(
                          hintText: 'Title',
                          filled: false,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                      SizedBox(height: tokens.itemGap),
                      Divider(color: tokens.outline),
                      SizedBox(height: tokens.itemGap),
                      TextField(
                        controller: _bodyController,
                        maxLines: null,
                        minLines: 8,
                        textCapitalization: TextCapitalization.sentences,
                        keyboardType: TextInputType.multiline,
                        style: context.text.bodyLarge,
                        decoration: const InputDecoration(
                          hintText: 'Write your note...',
                          filled: false,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                      SizedBox(height: tokens.sectionGap),
                      _CategoryField(
                        categories: state.categories,
                        selectedId: _selectedCategoryId,
                        selectedLabel: _selectedCategoryLabel,
                        onTap: () => _pickCategory(context, cubit),
                      ),
                      SizedBox(height: tokens.sectionGap),
                      TagChipsField(
                        tags: state.tags,
                        selectedLabels: _selectedTagLabels,
                        onToggle: _toggleTag,
                        onCreate: (label) => cubit.createTag(label),
                      ),
                      SizedBox(height: tokens.sectionGap),
                      FilledButton.icon(
                        onPressed: isSaving
                            ? null
                            : () => _save(context, cubit),
                        icon: isSaving
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.check),
                        label: const Text('Save note'),
                      ),
                      SizedBox(height: tokens.sectionGap),
                    ],
                  ),
          ),
        );
      },
    );
  }

  /// Opens the category picker and remembers the choice.
  ///
  /// The picker returns the chosen category's id, the sentinel for "no
  /// category", or null when the sheet was dismissed without a choice.
  Future<void> _pickCategory(
    BuildContext context,
    NoteEditorCubit cubit,
  ) async {
    final state = cubit.state;
    final categories = switch (state) {
      NoteEditorLoaded(:final categories) => categories,
      NoteEditorReady(:final categories) => categories,
      _ => const <Category>[],
    };

    final chosen = await CategoryPickerSheet.show(
      context,
      categories: categories,
      selectedId: _selectedCategoryId,
    );
    if (!mounted || chosen == null) {
      // The sheet was dismissed without a choice, so nothing changes.
      return;
    }

    setState(() {
      _selectedCategoryId = chosen == CategoryPickerSheet.noCategory
          ? null
          : chosen;
      _selectedCategoryLabel = chosen == CategoryPickerSheet.noCategory
          ? null
          : categories
                .where((category) => category.id == chosen)
                .map((category) => category.label)
                .firstOrNull;
      _categoryCleared = chosen == CategoryPickerSheet.noCategory;
    });
  }

  /// Adds a tag to the note, or takes it off.
  void _toggleTag(Tag tag) {
    setState(() {
      if (_selectedTagLabels.contains(tag.label)) {
        _selectedTagLabels.remove(tag.label);
      } else {
        _selectedTagLabels.add(tag.label);
      }
    });
  }

  Future<void> _save(BuildContext context, NoteEditorCubit cubit) async {
    final saved = await cubit.save(
      title: _titleController.text,
      body: _bodyController.text,
      categoryId: _selectedCategoryId,
      clearCategory: _categoryCleared,
      tagLabels: _selectedTagLabels,
    );

    if (!context.mounted) {
      return;
    }
    if (saved) {
      context.pop();
    }
  }

  Future<void> _onMenu(
    BuildContext context,
    NoteEditorCubit cubit,
    String value,
  ) async {
    switch (value) {
      case 'favourite':
        await cubit.toggleFavourite();
      case 'pin':
        await cubit.togglePinned();
      case 'archive':
        await cubit.toggleArchived();
      case 'delete':
        final confirmed = await _confirmDelete(context);
        if (confirmed && context.mounted) {
          final deleted = await cubit.delete();
          if (deleted && context.mounted) {
            context.pop();
          }
        }
    }
  }

  Future<bool> _confirmDelete(BuildContext context) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Delete this note?'),
          content: const Text(
            'The note is removed from this device. This cannot be undone.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Keep'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: dialogContext.tokens.danger,
                foregroundColor: dialogContext.tokens.surface,
              ),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );
    return result ?? false;
  }
}

/// The category control — a row that opens the category picker.
///
/// It reads like a field, so the note's metadata sits together: the title,
/// the body, the category, the tags.
class _CategoryField extends StatelessWidget {
  const _CategoryField({
    required this.categories,
    required this.selectedId,
    required this.selectedLabel,
    required this.onTap,
  });

  /// The categories the picker offers.
  final List<Category> categories;

  /// The chosen category's id.
  final String? selectedId;

  /// The chosen category's label, for display.
  final String? selectedLabel;

  /// Opens the picker.
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final hasCategory = selectedId != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.folder_outlined, size: 20, color: tokens.inkMuted),
            SizedBox(width: tokens.tightGap),
            Text('Category', style: context.text.titleSmall),
          ],
        ),
        SizedBox(height: tokens.tightGap),
        Material(
          color: tokens.surfaceSunken,
          borderRadius: BorderRadius.circular(tokens.radiusMedium),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(tokens.radiusMedium),
            child: Container(
              padding: EdgeInsets.symmetric(
                horizontal: tokens.itemGap,
                vertical: tokens.tightGap + 4,
              ),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(tokens.radiusMedium),
                border: Border.all(color: tokens.outline),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      hasCategory ? selectedLabel! : 'No category',
                      style: context.text.bodyLarge?.copyWith(
                        color: hasCategory ? tokens.ink : tokens.inkMuted,
                      ),
                    ),
                  ),
                  Icon(Icons.expand_more, size: 20, color: tokens.inkMuted),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
