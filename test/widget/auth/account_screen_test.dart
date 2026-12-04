import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mindspace/core/errors/mindspace_exception.dart';
import 'package:mindspace/features/auth/domain/auth_port.dart';
import 'package:mindspace/features/auth/domain/auth_session.dart';
import 'package:mindspace/features/auth/domain/auth_use_cases.dart';
import 'package:mindspace/features/auth/presentation/account_screen.dart';
import 'package:mindspace/features/auth/presentation/auth_cubit.dart';

/// A fake repository holding the session the test controls.
class FakeAuthRepository implements AuthRepository {
  /// Whether the repository reports a session.
  bool hasSession = true;

  /// Whether the repository was asked to sign out.
  bool didSignOut = false;

  @override
  Future<AuthSession?> currentSession() async => hasSession ? _session : null;

  @override
  Future<AuthSession> signUp({
    required String email,
    required String password,
  }) async => _session;

  @override
  Future<AuthSession> signIn({
    required String email,
    required String password,
  }) async => _session;

  @override
  Future<void> signOut() async {
    didSignOut = true;
  }

  @override
  Stream<AuthStatus> onStatusChanged() => const Stream<AuthStatus>.empty();

  static final AuthSession _session = AuthSession(
    user: const AuthUser(id: 'user-1', email: 'person@example.com'),
    accessToken: 'access-token',
    expiresAt: DateTime.utc(2026, 11, 30, 13),
  );
}

void main() {
  group('the account screen', () {
    late FakeAuthRepository repository;

    setUp(() {
      repository = FakeAuthRepository();
    });

    AuthCubit build() => AuthCubit(
      signInUseCase: SignIn(repository),
      signUpUseCase: SignUp(repository),
      signOutUseCase: SignOut(repository),
      repository: repository,
    );

    testWidgets('shows who is signed in', (tester) async {
      final cubit = build();
      await tester.pumpWidget(
        BlocProvider<AuthCubit>.value(
          value: cubit,
          child: const MaterialApp(home: AccountScreen()),
        ),
      );
      await cubit.start();
      await tester.pump();

      expect(find.text('person@example.com'), findsOneWidget);
      expect(find.text('Your account'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('counts the notes the cloud holds', (tester) async {
      final cubit = build();
      await tester.pumpWidget(
        BlocProvider<AuthCubit>.value(
          value: cubit,
          child: MaterialApp(
            home: AccountScreen(remoteNoteCount: () async => 7),
          ),
        ),
      );
      await cubit.start();
      await tester.pump();
      await tester.pump();

      // The enumeration by id the account screen shows before a restore runs
      // (AD-11).
      expect(find.text('7 notes in your cloud account.'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('says so when the count cannot be read', (tester) async {
      final cubit = build();
      await tester.pumpWidget(
        BlocProvider<AuthCubit>.value(
          value: cubit,
          child: MaterialApp(
            home: AccountScreen(
              remoteNoteCount: () async =>
                  throw const NetworkException(endpoint: 'notes'),
            ),
          ),
        ),
      );
      await cubit.start();
      await tester.pump();
      await tester.pump();

      expect(
        find.text(
          'Your cloud notes could not be counted. Your notes on this device '
          'are unaffected.',
        ),
        findsOneWidget,
      );

      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('signing out is offered and does not delete the notes', (
      tester,
    ) async {
      final cubit = build();
      await tester.pumpWidget(
        BlocProvider<AuthCubit>.value(
          value: cubit,
          child: const MaterialApp(home: AccountScreen()),
        ),
      );
      await cubit.start();
      await tester.pump();

      expect(find.text('Sign out'), findsOneWidget);
      expect(
        find.text(
          'Your notes are stored here first. Signing out does not delete '
          'them, and signing back in brings your cloud notes back.',
        ),
        findsOneWidget,
      );

      await tester.tap(find.text('Sign out'));
      await tester.pump();

      expect(repository.didSignOut, isTrue);
      expect(cubit.state, isA<AuthSignedOut>());

      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('says so when there is no session yet', (tester) async {
      repository.hasSession = false;
      final cubit = build();
      await tester.pumpWidget(
        BlocProvider<AuthCubit>.value(
          value: cubit,
          child: const MaterialApp(home: AccountScreen()),
        ),
      );
      await cubit.start();
      await tester.pump();

      // Without a session there is nothing to sign out of, so the screen
      // says what signing in would do instead.
      expect(find.text('No account yet'), findsOneWidget);
      expect(find.text('Sign out'), findsNothing);
      expect(
        find.text(
          'Sign in to back up your notes to your own cloud account, and to '
          'bring them back on another device.',
        ),
        findsOneWidget,
      );

      await tester.pumpWidget(const SizedBox.shrink());
    });
  });
}
