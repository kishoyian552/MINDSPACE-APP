---
tracker_id: ""
id: ""
type: epic
title: "Offline-first synchronisation"
parent: initiative-mindspace
covers: ["R9", "R10"]
sources:
  - _bmad-output/initiative-mindspace/product-brief.md
  - CLAUDE.md
companions:
  - _bmad-output/initiative-mindspace/architecture-mindspace/architecture-mindspace.md
after: [epic-app-foundation, epic-notes, epic-cloud-account]
assignee: ""
refined: false
hitl: false
risk: high
---

# Offline-first synchronisation

## Description

Every local write queues durably, drains to the cloud when connectivity returns without being repeated, and a note changed in two places resolves to an outcome that keeps both versions and tells the user which one won.

## Outcome

A person who writes a note on a train and opens it at home sees the same note, and never has to write it twice.

## Done when

- Every local create, edit, delete and flag change enqueues an outbox entry in the same transaction as the local write, so a write that succeeds locally cannot be lost from the queue.
- With the device offline, changes accumulate in the outbox; when connectivity returns, the queue drains to the cloud automatically, and the person never repeats the action.
- Draining is idempotent: running it twice over the same queue leaves the same state, and a partially-failed drain resumes rather than duplicating or dropping.
- The drain is a WorkManager job triggered by connectivity change, by app resume and by a periodic interval, and it keeps draining after the app process is killed on Android 14; the `dataSync` foreground-service type stays off, because a periodic worker that claims and drains the queue satisfies the requirement (AD-10).
- A note edited on two devices produces a resolved outcome in which neither version is silently dropped, and the app tells the person which version won and that a conflict occurred.
- The retained version is user-visible: the sync status surfaces a conflict count, and the note detail shows the retained version for review (AD-9).
- A note changed on another device is pulled into the local database under its original id, so the device local store stays the read source of truth (AD-11, AD-3).
- The home screen's Synchronization status shows the real state — up to date, pending changes, offline, syncing, or failed with a reason — read from the actual queue, not a placeholder.
- A note edited offline on the device, with the network restored afterwards, is visible from a second signed-in device.
- On sign-in the client enumerates the user remote notes by id and imports each under its original id, so a restore repopulates the same id space the device used before; the device never generates a competing id and the cloud stores the device id verbatim (AD-11).
- The drain is observed running on the physical phone with the network genuinely toggled, not simulated in a test.

- Claiming an outbox entry is one atomic conditional update, and at most one drain runs at a time — the connectivity trigger, the app-resume trigger and the WorkManager periodic worker share a process-wide mutex or a WorkManager unique-work name, so two drains cannot claim the same entry (AD-26).
- A note deleted on the device does not reappear when the drain applies a remote row for the same id — the tombstone outranks the remote row, and a remote row arriving after the tombstone has already drained is recorded as a conflict rather than a silent re-creation (AD-27).
- The drain and the conflict resolver write to notes-owned tables only through the notes epic's `NoteStore`, `OutboxStore` and `ConflictStore` ports — `features/sync/data/` contains no drift database and no table definition (AD-28).

## Boundaries

- This epic consumes the local outbox table and the notes-owned `conflicts` table, and the remote note table; it creates none of them. The local schema belongs to the notes epic and the remote table and RLS belong to the cloud epic (AD-5).
- Conflict resolution keeps both versions. The survivor is written to the live note and the other version is retained in the notes-owned `conflicts` table, carrying the note id, both versions, both timestamps and the resolution taken. Last-write-wins is a documented fallback for a case where a merge is impossible, never a silent drop, and a fallback is recorded in the `conflicts` table like any other resolution (AD-9).
- This epic does not decide who resolves a conflict when a person can — that question is open and its answer changes this epic's shape.
- The app does not claim end-to-end encryption of note content; this epic provides transport encryption only.
- Touch point: the local outbox table — owned by the notes epic, drained here.
- Touch point: the remote note table and RLS policies — owned by the cloud epic, written here.
- Must not change: a note written offline stays readable offline, and never waits on a network call to render.
- Must not change: the build loop runs one build at a time with hot reload preferred over rebuilds; the Gradle JVM heap is `-Xmx2G -XX:MaxMetaspaceSize=1G` to match the 8 GB host, and no Docker, background server or parallel agent run is started (AD-24).

## References

- parent — `_bmad-output/initiative-mindspace/initiative-mindspace.md`, Requirements R9–R10
- architecture — `_bmad-output/initiative-mindspace/architecture-mindspace/architecture-mindspace.md`, AD-3, AD-4, AD-5, AD-9, AD-10, AD-11, AD-19, AD-26, AD-27, AD-28
- architecture — `_bmad-output/initiative-mindspace/architecture-mindspace/architecture-mindspace.md`, Consistency Conventions
- product brief — `_bmad-output/initiative-mindspace/product-brief.md`, section 5
- project constraints — `CLAUDE.md`, Architecture

## Notes

- Decision: 2026-11-27 — conflict resolution keeps both versions and tells the user which one won, rather than resolving silently.
- Open question: for a note changed in two places, does the user resolve the conflict or does the app choose — the brief requires no data loss and no silent drop, but not who decides.
- Open question: what is the sync conflict policy for deletions — a note deleted on one device and edited on another is a case the brief does not cover.
