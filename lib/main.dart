import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import 'app/composition_root.dart';
import 'app/router.dart';
import 'core/logging/app_logger.dart';
import 'design_system/theme/mindspace_theme.dart';
import 'features/auth/data/supabase_bootstrap.dart';
import 'features/auth/presentation/auth_cubit.dart';
import 'features/auth/presentation/auth_gate.dart';
import 'features/home/domain/home_repository.dart';
import 'features/notes/domain/category_writer.dart';
import 'features/notes/domain/create_note.dart';
import 'features/notes/domain/note_repository.dart';
import 'features/sync/data/background_drain.dart';
import 'features/sync/data/sync_state_port.dart';
import 'features/sync/domain/sync_coordinator.dart';
import 'features/sync/presentation/sync_lifecycle_listener.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await configureDependencies();

  // The UI comes up first. Registering the background drain and starting the
  // connectivity trigger are platform calls that can take seconds, and
  // awaiting them before `runApp` leaves the native splash on screen while
  // the app is already running (AD-22).
  runApp(const MindspaceApp());

  // The background drain is registered with WorkManager so it keeps draining
  // after the app process is killed on Android 14 (AD-10).
  unawaited(_startSync());

  // The connectivity trigger starts the drain when the network returns
  // (AD-10). It never gates a read — every read resolves from the local
  // store (AD-3).

  // The provider's client is built after the first frame for the same reason
  // the drain registration is: it reads the Keystore through a platform
  // channel, and awaiting a platform call before `runApp` leaves the native
  // splash on screen while the app is already running (AD-22).
  unawaited(_startCloud());
}

/// Brings the sync machinery up without blocking the first frame.
Future<void> _startSync() async {
  try {
    await registerBackgroundDrain();
    locator<SyncCoordinator>().start();
  } on Exception {
    AppLogger.error('sync.startup');
  }
}

/// Builds the provider's client without blocking the first frame.
Future<void> _startCloud() async {
  try {
    await locator<SupabaseBootstrap>().initialize();
  } on Exception {
    AppLogger.error('auth.startup');
  }
}

/// The application root.
class MindspaceApp extends StatefulWidget {
  const MindspaceApp({super.key});

  @override
  State<MindspaceApp> createState() => _MindspaceAppState();
}

class _MindspaceAppState extends State<MindspaceApp> {
  late final SyncLifecycleListener _lifecycleListener;

  @override
  void initState() {
    super.initState();
    // The app-resume trigger — the third of the drain's three triggers
    // (AD-10). It goes through the same coordinator, so the process-wide
    // mutex keeps one drain running at a time (AD-26).
    _lifecycleListener = SyncLifecycleListener(locator<SyncCoordinator>());
    WidgetsBinding.instance.addObserver(_lifecycleListener);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(_lifecycleListener);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider<HomeRepository>(
          create: (context) => locator<HomeRepository>(),
        ),
        RepositoryProvider<NoteRepository>(
          create: (context) => locator<NoteRepository>(),
        ),
        RepositoryProvider<NoteWriter>(
          create: (context) => locator<NoteWriter>(),
        ),
        RepositoryProvider<CreateNote>(
          create: (context) => locator<CreateNote>(),
        ),
        RepositoryProvider<CategoryWriter>(
          create: (context) => locator<CategoryWriter>(),
        ),
        RepositoryProvider<OutboxStateReader>(
          create: (context) => locator<OutboxStateReader>(),
        ),
      ],
      // The auth cubit is app-level: it owns the session, and the gate holds
      // the whole tree while there is none (Consistency Conventions, AD-6).
      //
      // The gate sits *outside* the app shell on purpose: while there is no
      // session the router is never mounted, so a deep link cannot reach a
      // protected screen. The gate builds its own shell for the signed-out
      // case; the signed-in case hands off to the app's own shell.
      child: BlocProvider<AuthCubit>(
        create: (context) => locator<AuthCubit>()..start(),
        child: AuthGate(
          child: MaterialApp.router(
            title: 'Mindspace',
            debugShowCheckedModeBanner: false,
            theme: MindspaceTheme.light(),
            darkTheme: MindspaceTheme.dark(),
            themeMode: ThemeMode.system,
            routerConfig: appRouter,
          ),
        ),
      ),
    );
  }
}
