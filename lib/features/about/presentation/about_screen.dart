import 'package:material_ui/material_ui.dart';

import '../../../design_system/tokens/mindspace_tokens_x.dart';
import '../../../design_system/widgets/mindspace_mark.dart';

/// The About section.
///
/// It carries the creator acknowledgement (R16) and states plainly where a
/// user's notes live and that the cloud service can read them — the app makes
/// no end-to-end encryption claim (AD-21).
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  /// The creator acknowledgement. The exact wording is fixed (C8).
  static const String creatorCredit = 'Designed & Built by Prize';

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;

    return Scaffold(
      appBar: AppBar(title: const Text('About')),
      body: ListView(
        padding: EdgeInsets.symmetric(
          horizontal: tokens.gutter,
          vertical: tokens.sectionGap,
        ),
        children: [
          Center(child: MindspaceMark(size: 72)),
          SizedBox(height: tokens.itemGap),
          Text(
            'Mindspace',
            style: context.text.headlineSmall,
            textAlign: TextAlign.center,
          ),
          SizedBox(height: tokens.tightGap),
          Text(
            'Your mind, organised.',
            style: context.text.bodyLarge?.copyWith(
              color: tokens.inkMuted,
              fontStyle: FontStyle.italic,
            ),
            textAlign: TextAlign.center,
          ),
          SizedBox(height: tokens.sectionGap),
          _Section(
            title: 'Where your notes live',
            body:
                'Your notes are stored on this device first. When you sign '
                'in, they are backed up to your private cloud account, and '
                'they come back when you sign in again.',
          ),
          SizedBox(height: tokens.itemGap),
          _Section(
            title: 'Who can read them',
            body:
                'Your cloud account is protected so that only you can read '
                'your own notes. Your notes are sent over an encrypted '
                'connection, and your cloud service can read the contents of '
                'the notes you store there. Mindspace does not provide '
                'end-to-end encryption of note content.',
          ),
          SizedBox(height: tokens.itemGap),
          _Section(
            title: 'What the assistant does',
            body:
                'The assistant proposes summaries, tasks, key information and '
                'tags. Nothing it suggests changes a note until you approve '
                'it.',
          ),
          SizedBox(height: tokens.sectionGap),
          Divider(color: tokens.outline),
          SizedBox(height: tokens.sectionGap),
          Text(
            creatorCredit,
            style: context.text.titleMedium?.copyWith(
              letterSpacing: 0.3,
              fontWeight: FontWeight.w500,
            ),
            textAlign: TextAlign.center,
          ),
          SizedBox(height: tokens.tightGap),
          Text(
            'Version 1.0.0',
            style: context.text.bodySmall?.copyWith(color: tokens.inkMuted),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: context.text.titleSmall?.copyWith(color: tokens.inkStrong),
        ),
        SizedBox(height: tokens.tightGap),
        Text(body, style: context.text.bodyMedium?.copyWith(height: 1.55)),
      ],
    );
  }
}
