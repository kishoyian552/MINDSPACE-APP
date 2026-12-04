import 'dart:convert';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../design_system/tokens/mindspace_tokens_x.dart';
import '../../../design_system/widgets/mindspace_states.dart';
import '../../sync/data/sync_state_port.dart';
import '../../sync/domain/outbox_entry.dart';
import '../domain/category_writer.dart';
import '../domain/create_note.dart';
import '../domain/note.dart';
import '../domain/note_repository.dart';
import 'note_editor_cubit.dart';

/// A single note, read from the local store.
class NoteDetailScreen extends StatelessWidget {
  const NoteDetailScreen({super.key, required this.noteId});

  final String noteId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => NoteEditorCubit(
        createNote: context.read<CreateNote>(),
        writer: context.read<NoteWriter>(),
        repository: context.read<NoteRepository>(),
        categoryWriter: context.read<CategoryWriter>(),
      )..open(noteId),
      child: _NoteDetailView(noteId: noteId),
    );
  }
}

class _NoteDetailView extends StatefulWidget {
  const _NoteDetailView({required this.noteId});

  final String noteId;

  @override
  State<_NoteDetailView> createState() => _NoteDetailViewState();
}

class _NoteDetailViewState extends State<_NoteDetailView> {
  String get noteId => widget.noteId;

  /// The conflicts recorded for this note, so the retained version can be
  /// shown for review (AD-9).
  List<NoteConflict> _conflicts = const [];

  @override
  void initState() {
    super.initState();
    _loadConflicts();
  }

  /// Re-reads the note after the editor closes, so an edit or a delete is
  /// reflected here (AD-3).
  Future<void> _reloadAfterEdit() async {
    if (!mounted) {
      return;
    }
    await context.read<NoteEditorCubit>().open(noteId);
    await _loadConflicts();
  }

  /// Reads the conflicts retained for this note.
  Future<void> _loadConflicts() async {
    final reader = context.read<OutboxStateReader>();
    final conflicts = await reader.conflictsFor(noteId);
    if (!mounted) {
      return;
    }
    setState(() => _conflicts = conflicts);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final cubit = context.read<NoteEditorCubit>();

    return BlocBuilder<NoteEditorCubit, NoteEditorState>(
      builder: (context, state) {
        final loadedNote = state is NoteEditorLoaded ? state.note : null;

        return Scaffold(
          appBar: AppBar(
            title: const Text('Note'),
            actions: [
              if (state is NoteEditorLoaded)
                IconButton(
                  onPressed: () => cubit.toggleFavourite(),
                  icon: Icon(
                    state.note.isFavourite
                        ? Icons.star_rounded
                        : Icons.star_outline_rounded,
                  ),
                  tooltip: state.note.isFavourite
                      ? 'Remove from saved'
                      : 'Save',
                  color: state.note.isFavourite ? tokens.warning : null,
                ),
              if (state is NoteEditorLoaded)
                IconButton(
                  onPressed: () => cubit.togglePinned(),
                  icon: Icon(
                    state.note.isPinned
                        ? Icons.push_pin
                        : Icons.push_pin_outlined,
                  ),
                  tooltip: state.note.isPinned ? 'Unpin' : 'Pin to top',
                  color: state.note.isPinned ? tokens.accent : null,
                ),
              SizedBox(width: tokens.tightGap),
            ],
          ),
          body: SafeArea(
            child: switch (state) {
              NoteEditorReady() => const MindspaceLoading(),
              NoteEditorFailure(:final message) => MindspaceError(
                message: message,
                onRetry: () => context.read<NoteEditorCubit>().open(noteId),
              ),
              NoteEditorLoaded(:final note) => _NoteBody(
                note: note,
                conflicts: _conflicts,
              ),
            },
          ),
          floatingActionButton: loadedNote != null
              ? FloatingActionButton.extended(
                  onPressed: () async {
                    await context.pushNamed(
                      AppRoutes.noteEdit,
                      pathParameters: {'id': loadedNote.id},
                    );
                    await _reloadAfterEdit();
                  },
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Edit'),
                  tooltip: 'Edit this note',
                )
              : null,
        );
      },
    );
  }
}

class _NoteBody extends StatelessWidget {
  const _NoteBody({required this.note, required this.conflicts});

  final Note note;

  /// The conflicts retained for this note, so the retained version is
  /// user-visible (AD-9).
  final List<NoteConflict> conflicts;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;

    return ListView(
      padding: EdgeInsets.symmetric(
        horizontal: tokens.gutter,
        vertical: tokens.itemGap,
      ),
      children: [
        Text(note.title, style: context.text.headlineSmall),
        SizedBox(height: tokens.tightGap),
        Row(
          children: [
            Text(_formatDate(note.updatedAt), style: context.text.labelMedium),
            if (note.categoryLabel != null) ...[
              SizedBox(width: tokens.itemGap),
              // The pill opens the notes list narrowed to this category, so
              // the person can see what else is in it.
              InkWell(
                onTap: note.categoryId == null
                    ? null
                    : () => context.pushNamed(
                        AppRoutes.notesList,
                        queryParameters: {'categoryId': note.categoryId},
                      ),
                borderRadius: BorderRadius.circular(tokens.radiusSmall),
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: tokens.tightGap + 2,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: tokens.accentSoft,
                    borderRadius: BorderRadius.circular(tokens.radiusSmall),
                  ),
                  child: Text(
                    note.categoryLabel!,
                    style: context.text.labelSmall?.copyWith(
                      color: tokens.ink,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        for (final conflict in conflicts) ...[
          SizedBox(height: tokens.sectionGap),
          _RetainedVersion(conflict: conflict),
        ],
        SizedBox(height: tokens.sectionGap),
        Divider(color: tokens.outline),
        SizedBox(height: tokens.sectionGap),
        SelectableText(
          note.body.isEmpty ? 'This note is empty.' : note.body,
          style: context.text.bodyLarge,
        ),
        if (note.tagLabels.isNotEmpty) ...[
          SizedBox(height: tokens.sectionGap),
          Wrap(
            spacing: tokens.tightGap,
            runSpacing: tokens.tightGap,
            children: [
              for (final tag in note.tagLabels)
                Text(
                  '#$tag',
                  style: context.text.labelSmall?.copyWith(
                    color: tokens.accent,
                  ),
                ),
            ],
          ),
        ],
        SizedBox(height: tokens.sectionGap * 2),
      ],
    );
  }

  String _formatDate(DateTime value) {
    final local = value.toLocal();
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '${local.day}/${local.month}/${local.year} · $hour:$minute';
  }
}

/// The retained version of a conflicted note, shown for review (AD-9).
///
/// The app tells the user which version won and that a conflict occurred.
/// Neither version is silently dropped.
class _RetainedVersion extends StatelessWidget {
  const _RetainedVersion({required this.conflict});

  final NoteConflict conflict;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final retained = _decode(conflict.conflictingVersion);
    final isDelete = conflict.resolutionKind == 'delete_vs_update';

    return Container(
      padding: EdgeInsets.all(tokens.itemGap),
      decoration: BoxDecoration(
        color: tokens.warning,
        borderRadius: BorderRadius.circular(tokens.radiusMedium),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.merge_type, size: 17, color: tokens.surface),
              SizedBox(width: tokens.tightGap),
              Expanded(
                child: Text(
                  'A conflict occurred — the newer version won',
                  style: context.text.labelMedium?.copyWith(
                    color: tokens.surface,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: tokens.tightGap),
          Text(
            isDelete
                ? 'This note was deleted on this device and edited elsewhere. '
                      'The deletion was kept and the other version is shown here.'
                : 'The version kept for review:',
            style: context.text.bodyMedium?.copyWith(color: tokens.surface),
          ),
          if (!isDelete) ...[
            SizedBox(height: tokens.tightGap),
            Text(
              retained['title'] as String? ?? 'Untitled note',
              style: context.text.bodyMedium?.copyWith(
                color: tokens.surface,
                fontWeight: FontWeight.w600,
              ),
            ),
            if ((retained['body'] as String? ?? '').isNotEmpty) ...[
              SizedBox(height: tokens.tightGap),
              SelectableText(
                retained['body'] as String? ?? '',
                style: context.text.bodyMedium?.copyWith(color: tokens.surface),
              ),
            ],
          ],
          SizedBox(height: tokens.tightGap),
          Text(
            'Kept on ${_formatDate(conflict.detectedAt)}',
            style: context.text.labelSmall?.copyWith(color: tokens.surface),
          ),
        ],
      ),
    );
  }

  Map<String, dynamic> _decode(String json) {
    final decoded = jsonDecode(json);
    if (decoded is Map<String, dynamic>) {
      return decoded;
    }
    return const {};
  }

  String _formatDate(DateTime value) {
    final local = value.toLocal();
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '${local.day}/${local.month}/${local.year} · $hour:$minute';
  }
}
