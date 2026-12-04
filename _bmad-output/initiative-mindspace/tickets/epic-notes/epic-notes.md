---
tracker_id: ""
id: ""
type: epic
title: "Notes and local storage"
parent: initiative-mindspace
covers: ["R1", "R2", "R3", "R8"]
sources:
  - _bmad-output/initiative-mindspace/product-brief.md
  - CLAUDE.md
companions:
  - _bmad-output/initiative-mindspace/architecture-mindspace/architecture-mindspace.md
after: [epic-app-foundation]
assignee: ""
refined: false
hitl: false
risk: high
---

# Notes and local storage

## Description

A person creates, edits, organises, searches and deletes rich-text notes on the device, and every change is durable in local SQLite with no network involved; this epic owns the entire local schema, including the outbox table the sync worker later drains and the semantic index table the AI search later queries.

## Outcome

A person can capture and retrieve their notes on a plane, in a basement or with mobile data switched off, and everything they wrote is still there when they come back.

## Done when

- Every note carries a device-generated UUIDv7 primary key; the id is minted on the device, is identical on device and in the cloud, and is never reassigned (AD-11).
- A note can be created, edited and deleted on the device, and its rich-text content survives a close-and-reopen with formatting intact.
- Each note carries categories, tags, and favourite, pinned and archived flags, each independently settable and removable.
- Notes can be searched by keyword, filtered by category, tag, favourite, pinned and archived state, and sorted.
- With the device in airplane mode, a note can be created, edited, found by search and read — no screen waits on a network call.
- Every write is durable: after the app is killed and relaunched, the note is still there with its content intact.
- Every local write and its outbox entry land in one transaction - no code path writes an entity without enqueueing, and no code path enqueues without writing; a delete enqueues a tombstone entry carrying the note id and the delete timestamp (AD-4).
- The local schema holds the notes, the outbox and the semantic index tables, with migrations that run on an existing install without losing data.
- The local store is drift; `sqflite` is not a direct dependency and the app reaches SQLite only through drift. `sqlite3_flutter_libs` is never added as a direct dependency; the domain layer names neither drift nor sqflite (AD-2).
- The rich-text storage format is declared and fixed before the note schema migration is written - one format, chosen by this epic - and the rich-text content survives a close-and-reopen with formatting intact (spine Consistency Conventions; spine Deferred: rich-text editor interaction model and storage format).
- The ordinary create-note use case is a named deliverable of this epic, and it is the path a voice-captured transcript is saved through (AD-12).
- The notes, outbox and index are all exercised on the physical phone, not only in a test harness.

- The notes epic exposes `NoteStore`, `OutboxStore` and `ConflictStore` as the only write ports onto its tables, and the `conflicts` and `note_sync_state` tables live in its schema — no other epic adds a table or writes to one directly (AD-28).

## Boundaries

- This epic is local-only. It does not sync, authenticate, call an AI provider or record audio — those are sibling epics.
- The local schema is owned here and nowhere else: later epics consume these tables, they do not add their own.
- The outbox table exists and is written to from the start, but nothing drains it until the sync epic.
- The semantic index table exists and is written to from the start, but nothing queries it until the AI epic.
- The local index layout is fixed by this epic; the full-text search mechanism (FTS5 vs LIKE) is decided here, before the migration is written (spine Deferred: full-text search mechanism and the index's storage layout).
- The semantic index table's columns and storage layout are agreed with the AI epic before this epic's schema migration is written, because the spine defers the semantic-search mechanism (provider embeddings via the proxy vs a local on-device model) to the AI epic's refinement and the index layout binds to this epic's schema (AD-5, spine Deferred).
- The `conflicts` table is owned here; its columns are agreed with the sync epic before this epic's migration is written (AD-9, spine Deferred: sync conflict arbitration).
- All logging goes through the one logging facade in `core/`, taking structured non-content fields; no call site passes a note body (AD-17).
- The domain layer is pure Dart: no `package:flutter`, no data-layer packages.
- Touch point: the local SQLite database — owned here, consumed by the sync and AI epics.
- Must not change: a note written offline stays readable offline, and never waits on a network call to render.
- Must not change: the build loop runs one build at a time with hot reload preferred over rebuilds; the Gradle JVM heap is `-Xmx2G -XX:MaxMetaspaceSize=1G` to match the 8 GB host, and no Docker, background server or parallel agent run is started (AD-24).

## References

- parent — `_bmad-output/initiative-mindspace/initiative-mindspace.md`, Requirements R1–R3, R8
- architecture — `_bmad-output/initiative-mindspace/architecture-mindspace/architecture-mindspace.md`, AD-2, AD-3, AD-4, AD-5, AD-8, AD-11, AD-18, AD-28, AD-29
- architecture — `_bmad-output/initiative-mindspace/architecture-mindspace/architecture-mindspace.md`, Consistency Conventions
- product brief — `_bmad-output/initiative-mindspace/product-brief.md`, section 5
- project constraints — `CLAUDE.md`, Architecture
- project constraints — `CLAUDE.md`, Testing

## Notes

- Decision: 2026-11-27 — this epic owns the entire local schema, including the outbox and semantic index tables, so migration order is unambiguous and later epics never add tables.
- Decision: 2026-11-28 — the local database is drift over sqflite, and `sqflite` is not a direct dependency; the app reaches SQLite only through drift (AD-2). This supersedes the earlier assumption that the accessor was sqflite reached through a drift-style typed layer.
- Open question: the rich-text editor's format and interaction model are not chosen; the brief asks for rich-text editing without specifying the editor or how formatting is stored.
- Open question: the full-text search mechanism (FTS5 vs LIKE) and the index's storage layout are not chosen; the spine defers this to the notes epic's refinement, and the choice binds to this epic's schema.
- Open question: the per-layer test strategy and the coverage threshold per layer are not set; the spine defers this to the notes epic's refinement, with 80%+ line coverage on business logic as the ECC baseline.
- Decision: 2026-11-29 — the body is plain text and the search is `LIKE`. Deliberately reversible: FTS5 and rich-text are a separate append-only migration when the AI epic needs them.
- Decision: 2026-12-02 — **the category and tag management surfaces are built.** A category is one folder and a tag is a label a note carries many of; the editor has a category picker and tag chips, the home screen's "Categories" tile opens a categories screen, and the notes list has a category filter. All walked on `R58T34N6ARH`.
- Decision: 2026-12-02 — **a category's id and a tag's id are both device-generated UUIDv7s**, never slugs. The old tag slug collided on case and collapsed every non-Latin label to the same empty id, so '工作' and 'work' were one row and the second was silently dropped.
- Decision: 2026-12-02 — **categories are device-local.** The outbox is note-keyed, so a note's `categoryId` reference reaches the cloud but a category row's own existence, rename and deletion do not. Deleting a category that notes still use is **refused**, and the person is told how many notes use it — the schema declares no foreign keys, so a deleted category would leave those notes without a label.
- Decision: 2026-12-02 — **schema version is 3.** The v2 → v3 append-only migration makes the category and tag labels unique, de-duplicating first so it can never fail on an existing install. A duplicate label is a typed refusal, not a second row.
- Decision: 2026-12-02 — **`NoteQuery.tagIds` now works.** It was documented as working and silently ignored; it uses an EXISTS subquery against `note_tags`. `tags()` returns only the tags a note carries, and orphans are pruned.
