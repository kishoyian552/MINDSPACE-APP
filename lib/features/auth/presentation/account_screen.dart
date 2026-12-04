import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../design_system/tokens/mindspace_tokens_x.dart';
import '../../../design_system/widgets/mindspace_mark.dart';
import '../../../design_system/widgets/mindspace_states.dart';
import 'auth_cubit.dart';

/// The account surface.
///
/// It shows who is signed in, how many notes the cloud holds, and the way
/// out. Signing out does not delete anything: the local notes are untouched
/// (AD-18).
class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key, this.remoteNoteCount});

  /// How many notes the cloud holds for the signed-in user.
  ///
  /// It is the enumeration by id the account screen shows before a restore
  /// runs (AD-11). Null while it is being read.
  final Future<int> Function()? remoteNoteCount;

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  int? _noteCount;
  bool _countFailed = false;

  @override
  void initState() {
    super.initState();
    _loadCount();
  }

  Future<void> _loadCount() async {
    final read = widget.remoteNoteCount;
    if (read == null) {
      return;
    }
    try {
      final count = await read();
      if (mounted) {
        setState(() => _noteCount = count);
      }
    } on Exception {
      if (mounted) {
        setState(() => _countFailed = true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final cubit = context.read<AuthCubit>();

    return Scaffold(
      appBar: AppBar(title: const Text('Account')),
      body: BlocBuilder<AuthCubit, AuthState>(
        builder: (context, state) {
          final email = switch (state) {
            AuthSignedIn(:final user) => user.email,
            AuthRestoreFailed(:final user) => user.email,
            _ => '',
          };
          final hasSession = email.isNotEmpty;

          return ListView(
            padding: EdgeInsets.symmetric(
              horizontal: tokens.gutter,
              vertical: tokens.sectionGap,
            ),
            children: [
              Center(child: MindspaceMark(size: 56)),
              SizedBox(height: tokens.itemGap),
              Text(
                hasSession ? 'Your account' : 'No account yet',
                style: context.text.titleMedium,
                textAlign: TextAlign.center,
              ),
              SizedBox(height: tokens.tightGap),
              if (hasSession)
                Text(
                  email,
                  style: context.text.bodyMedium?.copyWith(
                    color: tokens.inkMuted,
                  ),
                  textAlign: TextAlign.center,
                ),
              SizedBox(height: tokens.sectionGap),
              if (hasSession) ...[
                _Section(
                  title: 'Cloud backup',
                  child: _noteCount == null && !_countFailed
                      ? const MindspaceLoading(label: 'Counting your notes')
                      : Text(
                          _countFailed
                              ? 'Your cloud notes could not be counted. Your '
                                    'notes on this device are unaffected.'
                              : '$_noteCount '
                                    '${_noteCount == 1 ? 'note' : 'notes'} in '
                                    'your cloud account.',
                          style: context.text.bodyMedium,
                        ),
                ),
                SizedBox(height: tokens.itemGap),
                _Section(
                  title: 'On this device',
                  child: Text(
                    'Your notes are stored here first. Signing out does not '
                    'delete them, and signing back in brings your cloud notes '
                    'back.',
                    style: context.text.bodyMedium,
                  ),
                ),
                SizedBox(height: tokens.sectionGap),
                OutlinedButton(
                  onPressed: () => cubit.signOut(),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: tokens.danger,
                    minimumSize: Size.fromHeight(tokens.minimumTarget),
                    side: BorderSide(color: tokens.danger),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(tokens.radiusMedium),
                    ),
                  ),
                  child: const Text('Sign out'),
                ),
              ] else
                _Section(
                  title: 'Cloud backup',
                  child: Text(
                    state is AuthUnavailable
                        ? 'This build has no cloud project, so everything you '
                              'write stays on this device.'
                        : 'Sign in to back up your notes to your own cloud '
                              'account, and to bring them back on another '
                              'device.',
                    style: context.text.bodyMedium,
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// A titled block of content.
class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: context.text.titleSmall),
        SizedBox(height: tokens.tightGap),
        child,
      ],
    );
  }
}
