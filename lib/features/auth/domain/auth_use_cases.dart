/// The auth epic's use cases.
///
/// Pure Dart: the domain layer imports only `package:mindspace/core/` and the
/// Dart SDK (AD-2).
library;

import 'auth_port.dart';
import 'auth_session.dart';

/// Signs in with an email and a password.
class SignIn {
  const SignIn(this._repository);

  final AuthRepository _repository;

  Future<AuthSession> call({required String email, required String password}) =>
      _repository.signIn(email: email, password: password);
}

/// Creates an account and signs in.
class SignUp {
  const SignUp(this._repository);

  final AuthRepository _repository;

  Future<AuthSession> call({required String email, required String password}) =>
      _repository.signUp(email: email, password: password);
}

/// Signs out and clears the persisted session.
class SignOut {
  const SignOut(this._repository);

  final AuthRepository _repository;

  Future<void> call() => _repository.signOut();
}

/// The outcome of a restore.
enum RestoreOutcome {
  /// The cloud had notes the device did not, and they were imported.
  restored,

  /// The cloud held nothing the device was missing.
  nothingToRestore,

  /// The restore did not complete. The session and the local notes are
  /// untouched — a failed restore never costs the user their data (AD-18).
  failed,
}

/// How a restore went.
class RestoreResult {
  const RestoreResult({required this.outcome, this.restoredCount = 0});

  /// What happened.
  final RestoreOutcome outcome;

  /// How many notes came back from the cloud.
  final int restoredCount;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RestoreResult &&
          other.outcome == outcome &&
          other.restoredCount == restoredCount;

  @override
  int get hashCode => Object.hash(outcome, restoredCount);
}

/// The auth epic's port onto the restore.
///
/// The restore itself is the sync epic's drain — its pull is the only code
/// permitted to write a remote row into the local store, and it imports each
/// row under its original device-generated id (AD-11, AD-28). The cloud epic
/// decides *when* the restore happens; the sync epic owns *how* it happens.
///
/// Declaring the port here keeps the dependency pointing one way: the auth
/// epic asks for a restore, and the sync epic answers.
abstract interface class RestoreTrigger {
  /// Runs one drain and reports how many notes came back from the cloud.
  ///
  /// The count is the number of remote rows the device did not have.
  Future<int> restore();

  /// How many notes the cloud holds for the signed-in user.
  ///
  /// This is the enumeration by id the account screen shows before a restore
  /// runs (AD-11).
  Future<int> remoteNoteCount();
}

/// Restores the signed-in user's notes from the cloud.
class RestoreNotes {
  const RestoreNotes(this._trigger);

  final RestoreTrigger _trigger;

  Future<RestoreResult> call() async {
    try {
      final restored = await _trigger.restore();
      return RestoreResult(
        outcome: restored > 0
            ? RestoreOutcome.restored
            : RestoreOutcome.nothingToRestore,
        restoredCount: restored,
      );
    } on Exception {
      return const RestoreResult(outcome: RestoreOutcome.failed);
    }
  }
}
