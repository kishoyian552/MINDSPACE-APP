import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../design_system/tokens/mindspace_tokens_x.dart';
import '../../../design_system/widgets/mindspace_note_card.dart';
import '../../../design_system/widgets/mindspace_states.dart';
import '../domain/note_repository.dart';
import 'notes_cubit.dart';

/// The note list.
///
/// Every note it shows is read from the local store through the repository —
/// nothing here is hardcoded placeholder content (AD-17).
class NotesListScreen extends StatelessWidget {
  const NotesListScreen({
    super.key,
    this.initialFilter,
    this.initialCategoryId,
  });

  /// The filter the list opens with, set by the home screen's tiles.
  final NotesFilter? initialFilter;

  /// The category the list opens narrowed to, if any.
  ///
  /// It is orthogonal to [initialFilter] — the list can show the saved notes
  /// in one category.
  final String? initialCategoryId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) {
        final cubit = NotesCubit(context.read<NoteRepository>());
        final filter = initialFilter;
        final categoryId = initialCategoryId;

        // The filter is applied after the first load so the list reads the
        // same local query the home screen does (AD-3).
        unawaited(
          cubit.load().then((_) async {
            switch (filter) {
              case NotesFilter.favourites:
                await cubit.filterFavourite(true);
              case NotesFilter.captured:
                await cubit.filterCaptured(true);
              case NotesFilter.all:
              case null:
                break;
            }
            if (categoryId != null) {
              await cubit.filterByCategory(categoryId);
            }
          }),
        );
        return cubit;
      },
      // The list re-reads the store whenever it regains focus, so a note
      // saved or deleted in the editor is reflected on return (AD-3).
      child: const _NotesListView(),
    );
  }
}

/// The filter a note list opens with.
enum NotesFilter { all, favourites, captured }

class _NotesListView extends StatefulWidget {
  const _NotesListView();

  @override
  State<_NotesListView> createState() => _NotesListViewState();
}

class _NotesListViewState extends State<_NotesListView> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Re-reads the store after a pushed route has closed.
  ///
  /// The list is mounted once, so a note saved or deleted in the editor would
  /// otherwise not appear until the screen was rebuilt. Reading the local
  /// store again keeps the list and the store in agreement (AD-3).
  Future<void> _reload() async {
    if (!mounted) {
      return;
    }
    await context.read<NotesCubit>().load();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final cubit = context.read<NotesCubit>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notes'),
        actions: [
          IconButton(
            onPressed: () => _openCategorySheet(context, cubit),
            icon: const Icon(Icons.folder_outlined),
            tooltip: 'Filter by category',
          ),
          IconButton(
            onPressed: () => _openSortSheet(context),
            icon: const Icon(Icons.sort),
            tooltip: 'Sort notes',
          ),
          SizedBox(width: tokens.tightGap),
        ],
      ),
      body: SafeArea(
        child: BlocBuilder<NotesCubit, NotesState>(
          builder: (context, state) {
            return switch (state) {
              NotesInitial() || NotesLoading() => const MindspaceLoading(),
              NotesFailure(:final message) => MindspaceError(
                message: message,
                onRetry: () => context.read<NotesCubit>().load(),
              ),
              NotesLoaded() => _NotesContent(
                state: state,
                controller: _controller,
                onSearch: cubit.search,
                onRouteCompleted: _reload,
              ),
            };
          },
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          await context.pushNamed(AppRoutes.noteCreate);
          await _reload();
        },
        icon: const Icon(Icons.add),
        label: const Text('New note'),
        tooltip: 'Write a new note',
      ),
    );
  }

  /// Opens the category filter sheet.
  ///
  /// It mirrors the sort sheet — the same drag handle, the same header, the
  /// same check icon for the selection. The category narrows the list
  /// *further*, so it is orthogonal to the saved/captured filter.
  Future<void> _openCategorySheet(
    BuildContext context,
    NotesCubit cubit,
  ) async {
    final state = cubit.state;
    if (state is! NotesLoaded) {
      return;
    }
    final categories = state.categories;
    final selected = state.query.categoryId;

    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: sheetContext.tokens.gutter,
                  vertical: sheetContext.tokens.tightGap,
                ),
                child: Text(
                  'Filter by category',
                  style: sheetContext.text.titleSmall?.copyWith(
                    color: sheetContext.tokens.inkMuted,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
              ListTile(
                title: const Text('All categories'),
                trailing: selected == null
                    ? Icon(Icons.check, color: sheetContext.tokens.accent)
                    : null,
                onTap: () {
                  cubit.filterByCategory(null);
                  Navigator.of(sheetContext).pop();
                },
              ),
              for (final category in categories)
                ListTile(
                  title: Text(category.label),
                  trailing: selected == category.id
                      ? Icon(Icons.check, color: sheetContext.tokens.accent)
                      : null,
                  onTap: () {
                    cubit.filterByCategory(category.id);
                    Navigator.of(sheetContext).pop();
                  },
                ),
              SizedBox(height: sheetContext.tokens.itemGap),
            ],
          ),
        );
      },
    );
  }

  Future<void> _openSortSheet(BuildContext context) async {
    final cubit = context.read<NotesCubit>();
    final current = cubit.state;

    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: sheetContext.tokens.gutter,
                  vertical: sheetContext.tokens.tightGap,
                ),
                child: Text(
                  'Sort by',
                  style: sheetContext.text.titleSmall?.copyWith(
                    color: sheetContext.tokens.inkMuted,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
              for (final sort in NoteSort.values)
                ListTile(
                  title: Text(sort.label),
                  trailing: current is NotesLoaded && current.query.sort == sort
                      ? Icon(Icons.check, color: sheetContext.tokens.accent)
                      : null,
                  onTap: () {
                    cubit.sortBy(sort);
                    Navigator.of(sheetContext).pop();
                  },
                ),
              SizedBox(height: sheetContext.tokens.itemGap),
            ],
          ),
        );
      },
    );
  }
}

class _NotesContent extends StatelessWidget {
  const _NotesContent({
    required this.state,
    required this.controller,
    required this.onSearch,
    required this.onRouteCompleted,
  });

  final NotesLoaded state;
  final TextEditingController controller;
  final void Function(String query) onSearch;

  /// Called after a pushed route completes, so the list re-reads the store
  /// (AD-3).
  final Future<void> Function() onRouteCompleted;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final cubit = context.read<NotesCubit>();

    return Column(
      children: [
        Padding(
          padding: EdgeInsets.symmetric(
            horizontal: tokens.gutter,
            vertical: tokens.itemGap,
          ),
          child: TextField(
            controller: controller,
            textInputAction: TextInputAction.search,
            onChanged: onSearch,
            decoration: const InputDecoration(
              hintText: 'Search your memories...',
              prefixIcon: Icon(Icons.search),
            ),
          ),
        ),
        if (state.isFiltered)
          Padding(
            padding: EdgeInsets.symmetric(horizontal: tokens.gutter),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '${state.notes.length} '
                    '${state.notes.length == 1 ? "note" : "notes"}',
                    style: context.text.labelMedium,
                  ),
                ),
                TextButton.icon(
                  onPressed: () {
                    controller.clear();
                    cubit.clearFilters();
                  },
                  icon: const Icon(Icons.close, size: 16),
                  label: const Text('Clear'),
                ),
              ],
            ),
          ),
        Expanded(
          child: state.notes.isEmpty
              ? MindspaceEmpty(
                  icon: state.isFiltered
                      ? Icons.search_off
                      : Icons.note_add_outlined,
                  title: state.isFiltered ? 'No matches' : 'No notes yet',
                  message: state.isFiltered
                      ? 'Nothing matched that filter. Try different words.'
                      : 'Capture a thought to see it here. Everything you '
                            'write stays on this device first.',
                )
              : ListView.builder(
                  padding: EdgeInsets.fromLTRB(
                    tokens.gutter,
                    tokens.itemGap,
                    tokens.gutter,
                    tokens.sectionGap * 2,
                  ),
                  itemCount: state.notes.length,
                  itemBuilder: (context, index) {
                    final note = state.notes[index];
                    return Padding(
                      padding: EdgeInsets.only(bottom: tokens.itemGap),
                      child: MindspaceNoteCard(
                        title: note.title,
                        preview: note.preview,
                        modifiedAt: note.modifiedAt,
                        categoryLabel: note.categoryLabel,
                        tagLabels: note.tagLabels,
                        isPinned: note.isPinned,
                        isFavourite: note.isFavourite,
                        onTap: () async {
                          await context.pushNamed(
                            AppRoutes.noteDetail,
                            pathParameters: {'id': note.id},
                          );
                          await onRouteCompleted();
                        },
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
