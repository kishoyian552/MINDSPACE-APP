import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../design_system/tokens/mindspace_tokens_x.dart';
import '../../../design_system/widgets/mindspace_mark.dart';
import 'auth_cubit.dart';

/// The sign-in surface — creates an account or signs in to an existing one.
///
/// The screen holds no business logic: it collects the address and the
/// password and hands them to the app-level [AuthCubit], which owns the
/// session (AD-6).
class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  bool _isSigningUp = false;
  bool _obscurePassword = true;

  /// True while a sign-in or a sign-up is in flight.
  bool _isSubmitting = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final cubit = context.read<AuthCubit>();

    return Scaffold(
      body: SafeArea(
        child: BlocBuilder<AuthCubit, AuthState>(
          builder: (context, state) {
            // The screen is busy only while a sign-in or a sign-up is in
            // flight. The initial restore has its own surface, so it does
            // not make the button spin.
            final isSubmitting = switch (state) {
              AuthRestoring() => _isSubmitting,
              _ => false,
            };
            final isEnabled = switch (state) {
              AuthRestoring() => false,
              _ => true,
            };
            final message = switch (state) {
              AuthSignedOut(:final message) => message,
              AuthFailure(:final message) => message,
              _ => null,
            };

            return SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                horizontal: tokens.gutter,
                vertical: tokens.sectionGap,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(child: MindspaceMark(size: 56)),
                  SizedBox(height: tokens.itemGap),
                  Text(
                    'Mindspace',
                    style: context.text.headlineSmall,
                    textAlign: TextAlign.center,
                  ),
                  SizedBox(height: tokens.tightGap),
                  Text(
                    _isSigningUp
                        ? 'Create an account to back up your notes.'
                        : 'Sign in to back up your notes.',
                    style: context.text.bodyMedium?.copyWith(
                      color: tokens.inkMuted,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  SizedBox(height: tokens.sectionGap),
                  TextField(
                    controller: _emailController,
                    enabled: isEnabled,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    autocorrect: false,
                    decoration: const InputDecoration(
                      labelText: 'Email',
                      prefixIcon: Icon(Icons.mail_outline),
                    ),
                  ),
                  SizedBox(height: tokens.itemGap),
                  TextField(
                    controller: _passwordController,
                    enabled: isEnabled,
                    obscureText: _obscurePassword,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _submit(context, cubit),
                    decoration: InputDecoration(
                      labelText: 'Password',
                      prefixIcon: const Icon(Icons.lock_outline),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscurePassword
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                        tooltip: _obscurePassword
                            ? 'Show password'
                            : 'Hide password',
                        onPressed: () => setState(
                          () => _obscurePassword = !_obscurePassword,
                        ),
                      ),
                    ),
                  ),
                  if (message != null) ...[
                    SizedBox(height: tokens.itemGap),
                    _MessageBanner(message: message),
                  ],
                  SizedBox(height: tokens.sectionGap),
                  FilledButton(
                    onPressed: isEnabled ? () => _submit(context, cubit) : null,
                    style: FilledButton.styleFrom(
                      minimumSize: Size.fromHeight(tokens.minimumTarget),
                    ),
                    child: isSubmitting
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              color: Colors.white,
                            ),
                          )
                        : Text(_isSigningUp ? 'Create account' : 'Sign in'),
                  ),
                  SizedBox(height: tokens.tightGap),
                  TextButton(
                    onPressed: isEnabled
                        ? () {
                            cubit.clearMessage();
                            setState(() => _isSigningUp = !_isSigningUp);
                          }
                        : null,
                    child: Text(
                      _isSigningUp
                          ? 'I already have an account'
                          : 'Create an account',
                    ),
                  ),
                  SizedBox(height: tokens.itemGap),
                  Text(
                    'Your notes stay on this device until you sign in. '
                    'Only you can read the ones in your cloud account.',
                    style: context.text.bodySmall?.copyWith(
                      color: tokens.inkMuted,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  void _submit(BuildContext context, AuthCubit cubit) {
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    if (email.isEmpty || password.isEmpty) {
      return;
    }
    setState(() => _isSubmitting = true);
    final attempt = _isSigningUp
        ? cubit.signUp(email: email, password: password)
        : cubit.signIn(email: email, password: password);
    // The button's spinner is cleared when the attempt settles. The cubit
    // emits its own state, so the screen only has to stop spinning.
    unawaited(
      attempt.whenComplete(() {
        if (mounted) {
          setState(() => _isSubmitting = false);
        }
      }),
    );
  }
}

/// The failure or explanation, stated plainly.
class _MessageBanner extends StatelessWidget {
  const _MessageBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: tokens.itemGap,
        vertical: tokens.tightGap,
      ),
      decoration: BoxDecoration(
        color: tokens.surfaceSunken,
        borderRadius: BorderRadius.circular(tokens.radiusSmall),
        border: Border.all(color: tokens.outline),
      ),
      child: Row(
        children: [
          Icon(Icons.info_outline, size: 18, color: tokens.inkMuted),
          SizedBox(width: tokens.tightGap),
          Expanded(child: Text(message, style: context.text.bodyMedium)),
        ],
      ),
    );
  }
}
