import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../design_system/theme/mindspace_theme.dart';
import '../../../design_system/widgets/mindspace_states.dart';
import 'auth_cubit.dart';
import 'sign_in_screen.dart';

/// The gate that holds the app's tree while there is no session.
///
/// The gate is stronger than a router redirect: when there is no session the
/// router is never mounted, so a deep link cannot reach a protected screen.
/// It also needs no `refreshListenable` and no `redirect` — the router stays
/// exactly as it is, with its paths declared once and reached by name (AD-6).
///
/// Signing out needs no navigation either: the cubit emits
/// [AuthSignedOut] and the gate swaps the tree.
///
/// The gate builds its **own** app shell for the signed-out case, because the
/// signed-in case hands off to the app's shell — and two shells must never
/// be alive at once. The shell is a single widget that swaps its home, so
/// switching between the two states never rebuilds it.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key, required this.child});

  /// The signed-in app — the router and everything under it.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AuthCubit, AuthState>(
      builder: (context, state) {
        // The app is usable without a cloud. The notes live on the device
        // and the local reads never wait on the network (AD-3), so a build
        // with no cloud project still shows the notes — it simply cannot
        // back them up.
        final usable = switch (state) {
          AuthSignedIn() || AuthRestoreFailed() || AuthUnavailable() => true,
          _ => false,
        };

        if (usable) {
          return child;
        }

        return MaterialApp(
          title: 'Mindspace',
          debugShowCheckedModeBanner: false,
          theme: MindspaceTheme.light(),
          darkTheme: MindspaceTheme.dark(),
          themeMode: ThemeMode.system,
          home: switch (state) {
            AuthRestoring() => const Scaffold(
              body: Center(
                child: MindspaceLoading(label: 'Restoring your session'),
              ),
            ),
            _ => const SignInScreen(),
          },
        );
      },
    );
  }
}
