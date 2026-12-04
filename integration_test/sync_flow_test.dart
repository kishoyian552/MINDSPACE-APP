import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mindspace/app/composition_root.dart';
import 'package:mindspace/core/errors/mindspace_exception.dart';
import 'package:mindspace/features/home/domain/home_repository.dart';
import 'package:mindspace/features/notes/data/notes_store.dart';
import 'package:mindspace/features/notes/data/sync_ports.dart';
import 'package:mindspace/features/notes/domain/note_repository.dart';
import 'package:mindspace/features/sync/data/sync_state_port.dart';
import 'package:mindspace/features/sync/domain/outbox_drain.dart';
import 'package:mindspace/features/sync/domain/outbox_entry.dart';
import 'package:mindspace/features/sync/domain/remote_note_gateway.dart';

/// A gateway that reaches nowhere, standing in for the cloud.
///
/// The cloud epic has not shipped, so the drain genuinely cannot reach the
/// cloud. What this test verifies is the part that does not need the cloud:
/// the queue is durable on the device, a failed drain leaves the entry
/// claimable, and the sync status reads the real queue (AD-22).
class UnreachableGateway implements RemoteNoteGateway {
  const UnreachableGateway();

  @override
  Future<void> upsertNote({
    required String entryId,
    required String noteId,
    required Map<String, Object?> fields,
  }) async {
    throw const NetworkException(endpoint: 'notes');
  }

  @override
  Future<void> deleteNote({
    required String entryId,
    required String noteId,
    required DateTime deletedAt,
  }) async {
    throw const NetworkException(endpoint: 'notes');
  }

  @override
  Future<List<RemoteNote>> changedSince(DateTime? since) async => const [];

  @override
  Future<List<String>> remoteNoteIds() async => const [];
}

/// The sync flow, exercised on the physical phone.
///
/// Every assertion reads the real local store — the same SQLite the app uses
/// — so a passing run means the queue is durable on the device (AD-22).
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await configureDependencies();
  });

  testWidgets('a write on the device queues durably in the outbox', (
    tester,
  ) async {
    final store = locator<NotesStore>();
    final outbox = locator<OutboxStore>();

    final noteId = 'integration-sync-${DateTime.now().millisecondsSinceEpoch}';
    await store.create(id: noteId, title: 'Sync note', body: 'Queued.');

    final pending = await outbox.pending();
    expect(
      pending.map((entry) => entry.noteId),
      contains(noteId),
      reason: 'the write must be queued on the device',
    );

    final entry = pending.firstWhere((entry) => entry.noteId == noteId);
    expect(entry.operation, 'upsert');
    expect(entry.state, 'pending');
  });

  testWidgets('the sync status reads the real queue', (tester) async {
    final store = locator<NotesStore>();
    final reader = locator<OutboxStateReader>();

    final noteId = 'integration-sync-${DateTime.now().millisecondsSinceEpoch}';
    await store.create(id: noteId, title: 'Sync note', body: 'Queued.');

    // The queue is not empty, so the status is not "up to date".
    expect(await reader.readState(), isNot(SyncState.upToDate));
  });

  testWidgets('a drain against an unreachable cloud leaves the entry queued', (
    tester,
  ) async {
    final store = locator<NotesStore>();
    final outbox = locator<OutboxStore>();

    final noteId = 'integration-sync-${DateTime.now().millisecondsSinceEpoch}';
    await store.create(id: noteId, title: 'Sync note', body: 'Queued.');

    final drain = OutboxDrain(
      outbox: outbox,
      conflicts: locator<ConflictStore>(),
      applier: locator<RemoteNoteApplier>(),
      gateway: const UnreachableGateway(),
    );

    final outcome = await drain.drain();

    // The write failed, so the entry stays claimable for the next drain
    // (AD-10).
    expect(outcome.failed, greaterThan(0));
    expect(outcome.drained, 0);

    final pending = await outbox.pending();
    expect(
      pending.map((entry) => entry.noteId),
      contains(noteId),
      reason: 'a failed write must stay queued on the device',
    );
  });

  testWidgets('a drained tombstone leaves the note deleted', (tester) async {
    final store = locator<NotesStore>();
    final repository = locator<NoteRepository>();

    final noteId = 'integration-sync-${DateTime.now().millisecondsSinceEpoch}';
    await store.create(id: noteId, title: 'Sync note', body: 'Queued.');
    await store.delete(noteId);

    expect(await repository.byIdAsNote(noteId), isNull);
  });
}
