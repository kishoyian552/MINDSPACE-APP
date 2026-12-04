import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../design_system/tokens/mindspace_tokens_x.dart';
import '../../../design_system/widgets/mindspace_mark.dart';
import '../../../design_system/widgets/mindspace_note_card.dart';
import '../../../design_system/widgets/mindspace_states.dart';
import '../domain/home_repository.dart';
import 'home_cubit.dart';

/// The home screen.
///
/// Every value it shows is read from the local store through the repository —
/// nothing here is hardcoded placeholder content (AD-17).
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => HomeCubit(context.read<HomeRepository>())..load(),
      child: const _HomeView(),
    );
  }
}

/// The home screen's content.
///
/// The screen is mounted once, so it re-reads the store when the route below
/// it completes — a note saved in the editor is then reflected in the counts
/// and in "Recent notes" (AD-3).
class _HomeView extends StatefulWidget {
  const _HomeView();

  @override
  State<_HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<_HomeView> {
  /// Re-reads the store after a pushed route has closed, so a note saved in
  /// the editor is reflected in the counts and in "Recent notes" (AD-3).
  Future<void> _reloadAfterRoute() async {
    if (!mounted) {
      return;
    }
    await context.read<HomeCubit>().load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: BlocBuilder<HomeCubit, HomeState>(
          builder: (context, state) {
            return switch (state) {
              HomeInitial() || HomeLoading() => const MindspaceLoading(),
              HomeFailure(:final message) => MindspaceError(
                message: message,
                onRetry: () => context.read<HomeCubit>().load(),
              ),
              HomeLoaded() => _HomeContent(
                state: state,
                onRouteCompleted: _reloadAfterRoute,
              ),
            };
          },
        ),
      ),
    );
  }
}

class _HomeContent extends StatelessWidget {
  const _HomeContent({required this.state, required this.onRouteCompleted});

  final HomeLoaded state;

  /// Called after a pushed route completes, so the home screen re-reads the
  /// store (AD-3).
  final Future<void> Function() onRouteCompleted;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final cubit = context.read<HomeCubit>();

    return CustomScrollView(
      slivers: [
        SliverAppBar(
          pinned: true,
          toolbarHeight: 72,
          titleSpacing: tokens.gutter,
          title: const _HomeTitle(),
          actions: [
            IconButton(
              onPressed: () => context.pushNamed(AppRoutes.account),
              icon: const Icon(Icons.account_circle_outlined),
              tooltip: 'Your account',
            ),
            IconButton(
              onPressed: () => context.pushNamed(AppRoutes.about),
              icon: const Icon(Icons.info_outline),
              tooltip: 'About Mindspace',
            ),
            SizedBox(width: tokens.tightGap),
          ],
        ),
        SliverPadding(
          padding: EdgeInsets.symmetric(horizontal: tokens.gutter),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              _SearchField(onSearch: cubit.search),
              SizedBox(height: tokens.sectionGap),
              if (state.isSearching)
                _SearchResults(results: state.searchResults!)
              else ...[
                _SyncStatusTile(
                  state: state.syncState,
                  conflictCount: state.conflictCount,
                ),
                SizedBox(height: tokens.sectionGap),
                _QuickActions(onRouteCompleted: onRouteCompleted),
                SizedBox(height: tokens.sectionGap),
                _BrowseTiles(
                  counts: state.counts,
                  onRouteCompleted: onRouteCompleted,
                ),
                SizedBox(height: tokens.sectionGap),
                _SectionHeader(title: 'Recent notes'),
                SizedBox(height: tokens.itemGap),
                if (state.recentNotes.isEmpty)
                  MindspaceEmpty(
                    icon: Icons.note_add_outlined,
                    title: 'No notes yet',
                    message:
                        'Capture a thought to see it here. Everything you '
                        'write stays on this device first.',
                    action: FilledButton.icon(
                      onPressed: () async {
                        await context.pushNamed(AppRoutes.noteCreate);
                        await onRouteCompleted();
                      },
                      icon: const Icon(Icons.edit_outlined),
                      label: const Text('Quick capture'),
                    ),
                  )
                else
                  for (final note in state.recentNotes)
                    Padding(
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
                    ),
              ],
              SizedBox(height: tokens.sectionGap),
            ]),
          ),
        ),
      ],
    );
  }
}

class _HomeTitle extends StatelessWidget {
  const _HomeTitle();

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Row(
      children: [
        MindspaceMark(size: 34),
        SizedBox(width: tokens.itemGap),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Mindspace', style: context.text.titleLarge),
            Text(
              'Your mind, organised.',
              style: context.text.bodySmall?.copyWith(
                color: tokens.inkMuted,
                fontStyle: FontStyle.italic,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _SearchField extends StatefulWidget {
  const _SearchField({required this.onSearch});

  final void Function(String query) onSearch;

  @override
  State<_SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends State<_SearchField> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _controller,
      textInputAction: TextInputAction.search,
      onChanged: widget.onSearch,
      decoration: const InputDecoration(
        hintText: 'Search your memories...',
        prefixIcon: Icon(Icons.search),
      ),
    );
  }
}

class _SyncStatusTile extends StatelessWidget {
  const _SyncStatusTile({required this.state, required this.conflictCount});

  final SyncState state;

  /// The number of conflicts awaiting the user's attention (AD-9).
  final int conflictCount;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final (label, icon, color) = switch (state) {
      SyncState.upToDate => (
        'Up to date',
        Icons.cloud_done_outlined,
        tokens.success,
      ),
      SyncState.pending => (
        'Pending changes',
        Icons.cloud_sync_outlined,
        tokens.accent,
      ),
      SyncState.offline => (
        'Offline',
        Icons.cloud_off_outlined,
        tokens.inkMuted,
      ),
      SyncState.syncing => ('Syncing', Icons.sync, tokens.accent),
      SyncState.failed => (
        'Sync failed',
        Icons.cloud_off_outlined,
        tokens.danger,
      ),
    };

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: tokens.itemGap + 2,
        vertical: tokens.itemGap,
      ),
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(tokens.radiusMedium),
        border: Border.all(color: tokens.outline),
      ),
      child: Row(
        children: [
          Icon(icon, size: 19, color: color),
          SizedBox(width: tokens.itemGap),
          Text('Synchronisation', style: context.text.bodyMedium),
          const Spacer(),
          if (conflictCount > 0) ...[
            _ConflictBadge(count: conflictCount),
            SizedBox(width: tokens.tightGap),
          ],
          Text(
            label,
            style: context.text.labelMedium?.copyWith(
              color: color,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// The conflict count the sync status surfaces (AD-9).
class _ConflictBadge extends StatelessWidget {
  const _ConflictBadge({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Semantics(
      label: '$count unresolved ${count == 1 ? 'conflict' : 'conflicts'}',
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: tokens.tightGap + 2,
          vertical: 2,
        ),
        decoration: BoxDecoration(
          color: tokens.warning,
          borderRadius: BorderRadius.circular(tokens.radiusSmall),
        ),
        child: Text(
          '$count',
          style: context.text.labelSmall?.copyWith(
            color: tokens.surface,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _QuickActions extends StatelessWidget {
  const _QuickActions({required this.onRouteCompleted});

  final Future<void> Function() onRouteCompleted;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Row(
      children: [
        Expanded(
          child: _ActionTile(
            icon: Icons.edit_outlined,
            label: 'Quick capture',
            onTap: () async {
              await context.pushNamed(AppRoutes.noteCreate);
              await onRouteCompleted();
            },
          ),
        ),
        SizedBox(width: tokens.itemGap),
        Expanded(
          child: _ActionTile(
            icon: Icons.mic_none,
            label: 'Voice capture',
            // The voice epic owns this surface. Until it exists, the control
            // is absent from the UI rather than a dead tap (AD-22).
            onTap: null,
          ),
        ),
        SizedBox(width: tokens.itemGap),
        Expanded(
          child: _ActionTile(
            icon: Icons.auto_awesome_outlined,
            label: 'AI assistant',
            // The AI epic owns this surface (AD-22).
            onTap: null,
          ),
        ),
      ],
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;

  /// Null when the surface belongs to an epic that has not shipped yet —
  /// the tile is rendered inert rather than as a dead tap (AD-22).
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final isEnabled = onTap != null;

    return Material(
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
          padding: EdgeInsets.symmetric(vertical: tokens.itemGap + 2),
          child: Column(
            children: [
              Icon(
                icon,
                size: 22,
                color: isEnabled ? tokens.accent : tokens.inkMuted,
              ),
              SizedBox(height: tokens.tightGap),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: tokens.tightGap),
                child: Text(
                  label,
                  style: context.text.labelMedium?.copyWith(
                    color: isEnabled ? tokens.ink : tokens.inkMuted,
                    fontWeight: FontWeight.w500,
                  ),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BrowseTiles extends StatelessWidget {
  const _BrowseTiles({required this.counts, required this.onRouteCompleted});

  final HomeCounts counts;
  final Future<void> Function() onRouteCompleted;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeader(title: 'Browse'),
        SizedBox(height: tokens.itemGap),
        _BrowseRow(
          icon: Icons.notes_outlined,
          label: 'All Notes',
          count: counts.all,
          onTap: () async {
            await context.pushNamed(AppRoutes.notesList);
            await onRouteCompleted();
          },
        ),
        _BrowseRow(
          icon: Icons.star_outline_rounded,
          label: 'Saved',
          count: counts.saved,
          onTap: () async {
            await context.pushNamed(
              AppRoutes.notesList,
              queryParameters: {'filter': 'favourites'},
            );
            await onRouteCompleted();
          },
        ),
        _BrowseRow(
          icon: Icons.schedule_outlined,
          label: 'Recently Captured',
          count: counts.recentlyCaptured,
          onTap: () async {
            await context.pushNamed(
              AppRoutes.notesList,
              queryParameters: {'filter': 'captured'},
            );
            await onRouteCompleted();
          },
        ),
        _BrowseRow(
          icon: Icons.folder_outlined,
          label: 'Categories',
          count: counts.categories,
          onTap: () async {
            await context.pushNamed(AppRoutes.categories);
            await onRouteCompleted();
          },
        ),
      ],
    );
  }
}

class _BrowseRow extends StatelessWidget {
  const _BrowseRow({
    required this.icon,
    required this.label,
    required this.count,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Padding(
      padding: EdgeInsets.only(bottom: tokens.tightGap),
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
            padding: EdgeInsets.symmetric(
              horizontal: tokens.itemGap + 2,
              vertical: tokens.tightGap + 2,
            ),
            child: Row(
              children: [
                Icon(icon, size: 20, color: tokens.accent),
                SizedBox(width: tokens.itemGap),
                Expanded(child: Text(label, style: context.text.bodyLarge)),
                Text(
                  '$count',
                  style: context.text.labelMedium?.copyWith(
                    color: tokens.inkMuted,
                  ),
                ),
                SizedBox(width: tokens.tightGap),
                Icon(Icons.chevron_right, size: 18, color: tokens.inkMuted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: context.text.titleSmall?.copyWith(
        color: context.tokens.inkMuted,
        letterSpacing: 0.8,
      ),
    );
  }
}

class _SearchResults extends StatelessWidget {
  const _SearchResults({required this.results});

  final List<NoteSummary> results;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    if (results.isEmpty) {
      return MindspaceEmpty(
        icon: Icons.search_off,
        title: 'No matches',
        message: 'Nothing matched that search. Try different words.',
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeader(title: '${results.length} results'),
        SizedBox(height: tokens.itemGap),
        for (final note in results)
          Padding(
            padding: EdgeInsets.only(bottom: tokens.itemGap),
            child: MindspaceNoteCard(
              title: note.title,
              preview: note.preview,
              modifiedAt: note.modifiedAt,
              categoryLabel: note.categoryLabel,
              tagLabels: note.tagLabels,
              isPinned: note.isPinned,
              isFavourite: note.isFavourite,
            ),
          ),
      ],
    );
  }
}
