import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../design_system/tokens/mindspace_tokens_x.dart';
import '../../../design_system/widgets/mindspace_states.dart';
import '../domain/category_writer.dart';
import '../domain/note.dart';
import '../domain/note_repository.dart';
import 'categories_cubit.dart';

/// The categories screen — the categories, their note counts, and the way to
/// make a new one.
///
/// A category is **device-local**: the outbox is note-keyed, so a category
/// row's own existence never reaches the cloud. A note's reference to one
/// does.
class CategoriesScreen extends StatelessWidget {
  const CategoriesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => CategoriesCubit(
        repository: context.read<NoteRepository>(),
        writer: context.read<CategoryWriter>(),
      )..load(),
      child: const _CategoriesView(),
    );
  }
}

class _CategoriesView extends StatelessWidget {
  const _CategoriesView();

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<CategoriesCubit>();

    return Scaffold(
      appBar: AppBar(title: const Text('Categories')),
      body: BlocConsumer<CategoriesCubit, CategoriesState>(
        listener: (context, state) {
          if (state is CategoriesLoaded && state.message != null) {
            ScaffoldMessenger.of(context)
                .showSnackBar(SnackBar(content: Text(state.message!)));
            cubit.clearMessage();
          }
        },
        builder: (context, state) {
          return switch (state) {
            CategoriesLoading() => const MindspaceLoading(),
            CategoriesFailure(:final message) => MindspaceError(
              message: message,
              onRetry: () => cubit.load(),
            ),
            CategoriesLoaded() => _CategoriesContent(
              state: state,
              cubit: cubit,
            ),
          };
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _createCategory(context, cubit),
        icon: const Icon(Icons.add),
        label: const Text('New category'),
      ),
    );
  }
}

class _CategoriesContent extends StatelessWidget {
  const _CategoriesContent({required this.state, required this.cubit});

  final CategoriesLoaded state;
  final CategoriesCubit cubit;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;

    if (state.categories.isEmpty) {
      return MindspaceEmpty(
        icon: Icons.folder_outlined,
        title: 'No categories yet',
        message:
            'Categories group your notes into one folder each. Make one to '
            'start organising.',
        action: FilledButton.icon(
          onPressed: () => _createCategory(context, cubit),
          icon: const Icon(Icons.add),
          label: const Text('New category'),
        ),
      );
    }

    return ListView.separated(
      padding: EdgeInsets.symmetric(
        horizontal: tokens.gutter,
        vertical: tokens.itemGap,
      ),
      itemCount: state.categories.length,
      separatorBuilder: (context, index) => SizedBox(height: tokens.tightGap),
      itemBuilder: (context, index) {
        final category = state.categories[index];
        final count = state.noteCounts[category.id] ?? 0;

        return Material(
          color: tokens.surface,
          borderRadius: BorderRadius.circular(tokens.radiusMedium),
          child: InkWell(
            onTap: () => context.pushNamed(
              AppRoutes.notesList,
              queryParameters: {'categoryId': category.id},
            ),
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
                  Icon(Icons.folder_outlined, size: 20, color: tokens.accent),
                  SizedBox(width: tokens.itemGap),
                  Expanded(
                    child: Text(
                      category.label,
                      style: context.text.bodyLarge,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Text(
                    '$count',
                    style: context.text.labelMedium?.copyWith(
                      color: tokens.inkMuted,
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.more_horiz, color: tokens.inkMuted),
                    tooltip: 'Category actions',
                    onPressed: state.busy
                        ? null
                        : () => _categoryActions(context, cubit, category),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Asks for a new category's name and creates it.
Future<void> _createCategory(
  BuildContext context,
  CategoriesCubit cubit,
) async {
  final label = await _askForName(context, title: 'New category');
  if (label == null || !context.mounted) {
    return;
  }
  await cubit.create(label);
}

/// The category's actions — rename or delete.
Future<void> _categoryActions(
  BuildContext context,
  CategoriesCubit cubit,
  Category category,
) async {
  final action = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (sheetContext) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListTile(
            leading: Icon(
              Icons.edit_outlined,
              color: sheetContext.tokens.accent,
            ),
            title: const Text('Rename'),
            onTap: () => Navigator.of(sheetContext).pop('rename'),
          ),
          ListTile(
            leading: Icon(
              Icons.delete_outline,
              color: sheetContext.tokens.danger,
            ),
            title: const Text('Delete'),
            onTap: () => Navigator.of(sheetContext).pop('delete'),
          ),
          SizedBox(height: sheetContext.tokens.itemGap),
        ],
      ),
    ),
  );
  if (action == null || !context.mounted) {
    return;
  }

  if (action == 'rename') {
    final label = await _askForName(
      context,
      title: 'Rename category',
      initial: category.label,
    );
    if (label == null || !context.mounted) {
      return;
    }
    await cubit.rename(category.id, label);
    return;
  }

  await cubit.delete(category.id);
}

/// Asks for a name.
///
/// The dialog owns its controller and disposes it when the dialog is
/// disposed — disposing it while the `TextField` is still listening to it
/// throws.
Future<String?> _askForName(
  BuildContext context, {
  required String title,
  String initial = '',
}) async {
  final result = await showDialog<String>(
    context: context,
    builder: (dialogContext) => _NameDialog(title: title, initial: initial),
  );

  if (result == null || result.isEmpty) {
    return null;
  }
  return result;
}

/// The dialog that asks for a category's name.
class _NameDialog extends StatefulWidget {
  const _NameDialog({required this.title, required this.initial});

  final String title;
  final String initial;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initial,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _controller,
        autofocus: true,
        decoration: const InputDecoration(labelText: 'Name'),
        onSubmitted: (value) => Navigator.of(context).pop(value.trim()),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_controller.text.trim()),
          child: const Text('Save'),
        ),
      ],
    );
  }
}
