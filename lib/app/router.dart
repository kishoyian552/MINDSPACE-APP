import 'package:go_router/go_router.dart';

import '../features/about/presentation/about_screen.dart';
import '../features/auth/presentation/account_screen.dart';
import '../features/auth/presentation/sign_in_screen.dart';
import '../features/home/presentation/home_screen.dart';
import '../features/notes/presentation/categories_screen.dart';
import '../features/notes/presentation/note_detail_screen.dart';
import '../features/notes/presentation/note_editor_screen.dart';
import '../features/notes/presentation/notes_list_screen.dart'
    show NotesFilter, NotesListScreen;
import '../features/sync/domain/remote_note_gateway.dart';
import 'composition_root.dart';

/// The app's routes, declared once and reached by name (AD-6).
///
/// No screen builds a route path by hand. The names below are the only place
/// a path string appears.
abstract final class AppRoutes {
  static const String home = 'home';
  static const String about = 'about';
  static const String notesList = 'notesList';
  static const String noteDetail = 'noteDetail';
  static const String noteCreate = 'noteCreate';
  static const String noteEdit = 'noteEdit';
  static const String signIn = 'signIn';
  static const String account = 'account';
  static const String categories = 'categories';

  static const String homePath = '/';
  static const String aboutPath = '/about';
  static const String notesListPath = '/notes';
  static const String noteCreatePath = '/notes/new';
  static const String noteDetailPath = '/notes/:id';
  static const String noteEditPath = '/notes/:id/edit';
  static const String signInPath = '/sign-in';
  static const String accountPath = '/account';
  static const String categoriesPath = '/categories';
}

final GoRouter appRouter = GoRouter(
  initialLocation: AppRoutes.homePath,
  routes: [
    GoRoute(
      path: AppRoutes.homePath,
      name: AppRoutes.home,
      builder: (context, state) => const HomeScreen(),
    ),
    GoRoute(
      path: AppRoutes.aboutPath,
      name: AppRoutes.about,
      builder: (context, state) => const AboutScreen(),
    ),
    GoRoute(
      path: AppRoutes.notesListPath,
      name: AppRoutes.notesList,
      builder: (context, state) {
        final filter = switch (state.uri.queryParameters['filter']) {
          'favourites' => NotesFilter.favourites,
          'captured' => NotesFilter.captured,
          _ => NotesFilter.all,
        };
        // A category narrows the list further — it is orthogonal to the
        // filter, so "saved notes in Work" is expressible.
        final categoryId = state.uri.queryParameters['categoryId'];
        return NotesListScreen(
          initialFilter: filter,
          initialCategoryId: categoryId,
        );
      },
    ),
    GoRoute(
      path: AppRoutes.noteCreatePath,
      name: AppRoutes.noteCreate,
      builder: (context, state) => const NoteEditorScreen(),
    ),
    GoRoute(
      path: AppRoutes.noteDetailPath,
      name: AppRoutes.noteDetail,
      builder: (context, state) =>
          NoteDetailScreen(noteId: state.pathParameters['id'] ?? ''),
    ),
    GoRoute(
      path: AppRoutes.noteEditPath,
      name: AppRoutes.noteEdit,
      builder: (context, state) =>
          NoteEditorScreen(noteId: state.pathParameters['id']),
    ),
    // The sign-in route exists so the path is declared once and reachable by
    // name. The gate renders the same screen directly while there is no
    // session, so a deep link can never reach a protected screen (AD-6).
    GoRoute(
      path: AppRoutes.signInPath,
      name: AppRoutes.signIn,
      builder: (context, state) => const SignInScreen(),
    ),
    GoRoute(
      path: AppRoutes.accountPath,
      name: AppRoutes.account,
      builder: (context, state) => AccountScreen(
        // The enumeration by id the account screen shows before a restore
        // runs (AD-11). The gateway is read at call time, so the router needs
        // no dependency on the composition root.
        remoteNoteCount: () async {
          final ids = await locator<RemoteNoteGateway>().remoteNoteIds();
          return ids.length;
        },
      ),
    ),
    GoRoute(
      path: AppRoutes.categoriesPath,
      name: AppRoutes.categories,
      builder: (context, state) => const CategoriesScreen(),
    ),
  ],
);
