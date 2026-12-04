import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mindspace/core/errors/mindspace_exception.dart';
import 'package:mindspace/features/auth/domain/auth_port.dart';
import 'package:mindspace/features/auth/domain/auth_session.dart';
import 'package:mindspace/features/auth/domain/auth_use_cases.dart';
import 'package:mindspace/features/auth/presentation/auth_cubit.dart';
import 'package:mindspace/features/auth/presentation/sign_in_screen.dart';

/// A fake repository holding the session the test controls.
class FakeAuthRepository implements AuthRepository {
  /// When set, every call raises this exception.
  Object? failure;

  /// Whether the repository was asked to sign in.
  bool didSignIn = false;

  /// Whether the repository was asked to sign up.
  bool didSignUp = false;

  @override
  Future<AuthSession?> currentSession() async => null;

  @override
  Future<AuthSession> signUp({
    required String email,
    required String password,
  }) async {
    didSignUp = true;
    final error = failure;
    if (error != null) {
      throw error;
    }
    return _session();
  }

  @override
  Future<AuthSession> signIn({
    required String email,
    required String password,
  }) async {
    didSignIn = true;
    final error = failure;
    if (error != null) {
      throw error;
    }
    return _session();
  }

  @override
  Future<void> signOut() async {}

  @override
  Stream<AuthStatus> onStatusChanged() => const Stream<AuthStatus>.empty();

  AuthSession _session() => AuthSession(
    user: const AuthUser(id: 'user-1', email: 'person@example.com'),
    accessToken: 'access-token',
    expiresAt: DateTime.utc(2026, 11, 30, 13),
  );
}

void main() {
  group('the sign-in screen', () {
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

    testWidgets('asks for an email and a password', (tester) async {
      final cubit = build();
      await tester.pumpWidget(
        BlocProvider<AuthCubit>.value(
          value: cubit,
          child: const MaterialApp(home: SignInScreen()),
        ),
      );
      await cubit.start();
      await tester.pump();

      expect(find.text('Email'), findsOneWidget);
      expect(find.text('Password'), findsOneWidget);
      expect(find.text('Sign in'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('signing in passes the address and the password', (
      tester,
    ) async {
      final cubit = build();
      await tester.pumpWidget(
        BlocProvider<AuthCubit>.value(
          value: cubit,
          child: const MaterialApp(home: SignInScreen()),
        ),
      );
      await cubit.start();
      await tester.pump();

      await tester.enterText(
        find.byType(TextField).first,
        'person@example.com',
      );
      await tester.enterText(find.byType(TextField).last, 'secret');
      await tester.tap(find.text('Sign in'));
      await tester.pump();

      expect(repository.didSignIn, isTrue);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('the screen switches to creating an account', (tester) async {
      final cubit = build();
      await tester.pumpWidget(
        BlocProvider<AuthCubit>.value(
          value: cubit,
          child: const MaterialApp(home: SignInScreen()),
        ),
      );
      await cubit.start();
      await tester.pump();

      await tester.tap(find.text('Create an account'));
      await tester.pump();

      expect(find.text('Create account'), findsOneWidget);
      expect(
        find.text('Create an account to back up your notes.'),
        findsOneWidget,
      );

      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('creating an account passes the address and the password', (
      tester,
    ) async {
      final cubit = build();
      await tester.pumpWidget(
        BlocProvider<AuthCubit>.value(
          value: cubit,
          child: const MaterialApp(home: SignInScreen()),
        ),
      );
      await cubit.start();
      await tester.pump();

      await tester.tap(find.text('Create an account'));
      await tester.pump();

      await tester.enterText(
        find.byType(TextField).first,
        'person@example.com',
      );
      await tester.enterText(find.byType(TextField).last, 'secret');
      await tester.tap(find.text('Create account'));
      await tester.pump();

      expect(repository.didSignUp, isTrue);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('a failure is stated plainly on the screen', (tester) async {
      final cubit = build();
      await tester.pumpWidget(
        BlocProvider<AuthCubit>.value(
          value: cubit,
          child: const MaterialApp(home: SignInScreen()),
        ),
      );
      await cubit.start();
      await tester.pump();

      repository.failure = const AuthRequiredException();
      await cubit.signIn(email: 'person@example.com', password: 'wrong');
      await tester.pump();

      expect(
        find.text('That email and password do not match.'),
        findsOneWidget,
      );

      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('the password can be shown and hidden', (tester) async {
      final cubit = build();
      await tester.pumpWidget(
        BlocProvider<AuthCubit>.value(
          value: cubit,
          child: const MaterialApp(home: SignInScreen()),
        ),
      );
      await cubit.start();
      await tester.pump();

      // The password starts obscured.
      expect(
        tester.widget<TextField>(find.byType(TextField).last).obscureText,
        isTrue,
      );

      await tester.tap(find.byTooltip('Show password'));
      await tester.pump();

      expect(
        tester.widget<TextField>(find.byType(TextField).last).obscureText,
        isFalse,
      );

      await tester.pumpWidget(const SizedBox.shrink());
    });
  });
}
