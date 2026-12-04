import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mindspace/features/auth/domain/auth_port.dart';
import 'package:mindspace/features/auth/domain/auth_session.dart';
import 'package:mindspace/features/auth/domain/auth_use_cases.dart';
import 'package:mindspace/features/auth/presentation/auth_cubit.dart';
import 'package:mindspace/features/auth/presentation/auth_gate.dart';

/// A fake repository holding the session the test controls.
class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({this.session});

  /// The session the repository reports.
  AuthSession? session;

  @override
  Future<AuthSession?> currentSession() async => session;

  @override
  Future<AuthSession> signUp({
    required String email,
    required String password,
  }) async => throw UnimplementedError();

  @override
  Future<AuthSession> signIn({
    required String email,
    required String password,
  }) async => throw UnimplementedError();

  @override
  Future<void> signOut() async {}

  @override
  Stream<AuthStatus> onStatusChanged() => const Stream<AuthStatus>.empty();
}

/// The signed-in app, standing in for the router.
class _SignedInApp extends StatelessWidget {
  const _SignedInApp();

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      home: Scaffold(body: Center(child: Text('The signed-in app'))),
    );
  }
}

AuthCubit _cubit({bool isCloudConfigured = true, AuthSession? session}) {
  final repository = FakeAuthRepository(session: session);
  return AuthCubit(
    signInUseCase: SignIn(repository),
    signUpUseCase: SignUp(repository),
    signOutUseCase: SignOut(repository),
    repository: repository,
    isCloudConfigured: isCloudConfigured,
  );
}

/// A live session for the signed-in case.
AuthSession _session() => AuthSession(
  user: const AuthUser(id: 'user-1', email: 'person@example.com'),
  accessToken: 'access-token',
  expiresAt: DateTime.utc(2026, 11, 30, 13),
);

void main() {
  group('the auth gate', () {
    testWidgets('shows the restoring surface while the session is read', (
      tester,
    ) async {
      await tester.pumpWidget(
        BlocProvider<AuthCubit>.value(
          value: _cubit(),
          child: const AuthGate(child: _SignedInApp()),
        ),
      );

      expect(find.text('Restoring your session'), findsOneWidget);
      expect(find.text('The signed-in app'), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('shows the sign-in screen when there is no session', (
      tester,
    ) async {
      final cubit = _cubit();
      await tester.pumpWidget(
        BlocProvider<AuthCubit>.value(
          value: cubit,
          child: const AuthGate(child: _SignedInApp()),
        ),
      );

      // The gate decides for itself in the signed-out case.
      await cubit.start();
      // A bounded pump rather than `pumpAndSettle`: the sign-in screen's
      // text fields blink their cursors forever, so the tree never settles.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Sign in to back up your notes.'), findsOneWidget);
      expect(find.text('The signed-in app'), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('shows the signed-in app when a session exists', (
      tester,
    ) async {
      final cubit = _cubit(session: _session());
      await tester.pumpWidget(
        BlocProvider<AuthCubit>.value(
          value: cubit,
          child: const AuthGate(child: _SignedInApp()),
        ),
      );

      await cubit.start();
      await tester.pumpAndSettle();

      expect(find.text('The signed-in app'), findsOneWidget);
      expect(find.text('Sign in to back up your notes.'), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('the app is usable when the cloud is not configured', (
      tester,
    ) async {
      final cubit = _cubit(isCloudConfigured: false);
      await tester.pumpWidget(
        BlocProvider<AuthCubit>.value(
          value: cubit,
          child: const AuthGate(child: _SignedInApp()),
        ),
      );

      await cubit.start();
      await tester.pumpAndSettle();

      // The notes live on the device and the local reads never wait on the
      // network (AD-3), so a build with no cloud project still shows the
      // notes. It simply cannot back them up.
      expect(find.text('The signed-in app'), findsOneWidget);
      expect(find.text('Sign in to back up your notes.'), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
    });
  });
}
