import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:get_it/get_it.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/config.dart';
import '../features/auth/data/auth_session_store.dart';
import '../features/auth/data/cloud_restore_trigger.dart';
import '../features/auth/data/secure_storage_local_storage.dart';
import '../features/auth/data/session_refresher.dart';
import '../features/auth/data/session_token_reader_impl.dart';
import '../features/auth/data/supabase_auth_repository_impl.dart';
import '../features/auth/data/supabase_bootstrap.dart';
import '../features/auth/domain/auth_port.dart';
import '../features/auth/domain/auth_use_cases.dart';
import '../features/auth/presentation/auth_cubit.dart';
import '../features/home/data/home_repository_impl.dart';
import '../features/home/domain/home_repository.dart';
import '../features/notes/data/local/app_database.dart';
import '../features/notes/data/notes_store.dart';
import '../features/notes/data/sync_ports.dart';
import '../features/notes/domain/category_writer.dart';
import '../features/notes/domain/create_note.dart';
import '../features/notes/domain/note_repository.dart';
import '../features/sync/data/connectivity_signal_impl.dart';
import '../features/sync/data/remote_note_gateway_impl.dart';
import '../features/sync/data/sync_state_port.dart';
import '../features/sync/domain/outbox_drain.dart';
import '../features/sync/domain/remote_note_gateway.dart';
import '../features/sync/domain/session_port.dart';
import '../features/sync/domain/sync_coordinator.dart';

final GetIt locator = GetIt.instance;

/// Wires the app's dependencies (AD-6).
///
/// The domain interfaces are registered here and the data layer implements
/// them, so nothing outside this file knows which store backs which use case.
Future<void> configureDependencies() async {
  locator
    ..registerLazySingleton<AppDatabase>(AppDatabase.new)
    ..registerLazySingleton<NotesStore>(
      () => NotesStore(locator<AppDatabase>()),
    )
    ..registerLazySingleton<NoteStore>(() => locator<NotesStore>())
    ..registerLazySingleton<NoteRepository>(() => locator<NotesStore>())
    ..registerLazySingleton<NoteWriter>(() => locator<NotesStore>())
    ..registerLazySingleton<CategoryWriter>(() => locator<NotesStore>())
    ..registerLazySingleton<OutboxStore>(() => locator<NotesStore>())
    ..registerLazySingleton<ConflictStore>(() => locator<NotesStore>())
    ..registerLazySingleton<RemoteNoteApplier>(() => locator<NotesStore>())
    ..registerLazySingleton<CreateNote>(() => CreateNote(locator<NoteWriter>()))
    ..registerLazySingleton<OutboxStateReader>(
      () => OutboxStateReaderImpl(
        locator<OutboxStore>(),
        locator<ConflictStore>(),
      ),
    )
    ..registerLazySingleton<HomeRepository>(
      () => HomeRepositoryImpl(
        notes: locator<NoteStore>(),
        outbox: locator<OutboxStateReader>(),
        connectivity: locator<ConnectivitySignal>(),
      ),
    )
    ..registerLazySingleton<Connectivity>(Connectivity.new)
    ..registerLazySingleton<ConnectivitySignal>(
      () => ConnectivitySignalImpl(locator<Connectivity>()),
    )
    ..registerLazySingleton<http.Client>(http.Client.new)
    ..registerLazySingleton<FlutterSecureStorage>(FlutterSecureStorage.new)
    ..registerLazySingleton<SecureStorageLocalStorage>(
      () => SecureStorageLocalStorage(storage: locator<FlutterSecureStorage>()),
    )
    ..registerLazySingleton<AuthSessionStore>(
      () =>
          AuthSessionStore(localStorage: locator<SecureStorageLocalStorage>()),
    )
    ..registerLazySingleton<SessionRefresher>(
      () => SessionRefresher(
        baseUrl: AppConfig.supabaseUrl,
        anonKey: AppConfig.supabaseAnonKey,
        httpClient: locator<http.Client>(),
      ),
    )
    ..registerLazySingleton<SupabaseBootstrap>(
      () => SupabaseBootstrap(secureStorage: locator<FlutterSecureStorage>()),
    )
    // The sync epic's port onto the session, satisfied by the auth epic.
    //
    // Without a configured cloud the honest implementation is the one that
    // reports no session: every remote call then raises
    // `AuthRequiredException` and the drain leaves its entries claimable.
    // That is not a stub pretending to work — the drain genuinely cannot
    // reach the cloud without the auth epic (AD-22).
    ..registerLazySingleton<SessionTokenReader>(
      () => AppConfig.isCloudConfigured
          ? SecureSessionTokenReader(
              store: locator<AuthSessionStore>(),
              refresher: locator<SessionRefresher>(),
            )
          : const NoSessionTokenReader(),
    )
    ..registerLazySingleton<AuthSessionReader>(
      () => SecureAuthSessionReader(
        reader: SecureSessionTokenReader(
          store: locator<AuthSessionStore>(),
          refresher: locator<SessionRefresher>(),
        ),
      ),
    )
    ..registerLazySingleton<AuthRepository>(
      () => SupabaseAuthRepositoryImpl(
        // The client is read at call time: it does not exist until the
        // bootstrap has run, and the bootstrap runs after the first frame.
        client: () => Supabase.instance.client,
        store: locator<AuthSessionStore>(),
      ),
    )
    ..registerLazySingleton<SignIn>(() => SignIn(locator<AuthRepository>()))
    ..registerLazySingleton<SignUp>(() => SignUp(locator<AuthRepository>()))
    ..registerLazySingleton<SignOut>(() => SignOut(locator<AuthRepository>()))
    ..registerLazySingleton<RestoreTrigger>(
      () => CloudRestoreTrigger(
        coordinator: locator<SyncCoordinator>(),
        gateway: locator<RemoteNoteGateway>(),
      ),
    )
    ..registerLazySingleton<RestoreNotes>(
      () => RestoreNotes(locator<RestoreTrigger>()),
    )
    ..registerLazySingleton<AuthCubit>(
      () => AuthCubit(
        signInUseCase: locator<SignIn>(),
        signUpUseCase: locator<SignUp>(),
        signOutUseCase: locator<SignOut>(),
        repository: locator<AuthRepository>(),
        restoreNotes: locator<RestoreNotes>(),
        isCloudConfigured: AppConfig.isCloudConfigured,
      ),
    )
    ..registerLazySingleton<RemoteNoteGateway>(
      () => RemoteNoteGatewayImpl(
        baseUrl: AppConfig.supabaseUrl,
        anonKey: AppConfig.supabaseAnonKey,
        accessToken: () => locator<SessionTokenReader>().accessToken(),
        httpClient: locator<http.Client>(),
      ),
    )
    ..registerLazySingleton<OutboxDrain>(
      () => OutboxDrain(
        outbox: locator<OutboxStore>(),
        conflicts: locator<ConflictStore>(),
        applier: locator<RemoteNoteApplier>(),
        gateway: locator<RemoteNoteGateway>(),
      ),
    )
    ..registerLazySingleton<SyncCoordinator>(
      () => SyncCoordinator(
        drain: locator<OutboxDrain>(),
        connectivity: locator<ConnectivitySignal>(),
      ),
    );
}
