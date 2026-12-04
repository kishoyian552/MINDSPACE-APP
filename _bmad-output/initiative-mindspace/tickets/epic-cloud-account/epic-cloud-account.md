---
tracker_id: ""
id: ""
type: epic
title: "Cloud account and backup"
parent: initiative-mindspace
covers: ["R11", "R12"]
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

# Cloud account and backup

## Description

A person signs in with a Supabase-backed account, reads and writes only their own notes under Row Level Security, and finds their notes and session restored after a reinstall; this epic owns the remote note table, the RLS policies and the server-side AI and speech proxy host that later epics call.

## Outcome

A person's notes outlive the phone they were written on, and nobody else's notes can reach them regardless of what the client sends.

## Done when

- A person signs up and signs in with an email and password against a Supabase project, and the session survives an app restart.
- The remote note table and its Row Level Security policies exist, and a signed-in user reading or writing another user's note row is refused by the server — verified by the server refusing, not by the client hiding it.
- Session tokens are held in Android Keystore-backed secure storage, never in plain preferences or plain files. This is done by constructing the `SupabaseClient` with an explicit `flutter_secure_storage`-backed `LocalStorage` — `supabase_flutter` 2.18.3 otherwise defaults its session storage to `shared_preferences` (AD-19).
- After uninstalling the app, reinstalling, and signing in again, the person's notes are back.
- The server-side AI and speech proxy host exists and is reachable with the same auth the app uses, exposing the routes the AI and voice epics call, with a request-logging policy that never writes note content, tokens or transcript text.
- The host ships with route scaffolding and one stub route per adapter - AI and speech - so neither adapter epic waits on the host being finished; every route verifies the caller Supabase JWT before dispatch; every route returns the same error envelope `{ "error": { "code": <string>, "message": <string>, "retryable": <bool> } }`; a stub route returns that envelope with `code` set to `NOT_IMPLEMENTED` and `retryable` false; and no request or response body is logged, for JSON routes and for multipart audio routes alike (AD-7).
- The Supabase URL and anon key come from `--dart-define`, and no genuine service-role or provider secret exists anywhere in the Flutter application.
- The proxy is a single deployable on the Supabase project edge runtime, reachable only over TLS, with its provider keys in the deployment environment and never in the repository (AD-24).
- Sign-in, sign-out and restore are all exercised on the physical phone.

## Boundaries

- This epic builds the account, the remote schema, the RLS policies and the proxy host. It does not drain an outbox to the cloud — that is the sync epic — and it does not implement the AI or speech provider adapters.
- The proxy host owns routing, auth forwarding, request-logging policy and error shape. Each provider adapter inside it is owned by the epic that uses it.
- The sync worker in the next epic is the only writer that pushes local changes to this epic's remote table.
- The app does not claim end-to-end encryption of note content; this epic provides transport encryption and server-enforced access control, and nothing more.
- Touch point: the Supabase project — the hosted Postgres and auth backend; owner: this epic.
- Touch point: the server-side AI and speech proxy host — consumed by the AI and voice epics; owner: this epic.
- Must not change: a note's remote row is readable only by its owner, enforced by the server.
- Must not change: the build loop runs one build at a time with hot reload preferred over rebuilds; the Gradle JVM heap is `-Xmx2G -XX:MaxMetaspaceSize=1G` to match the 8 GB host, and no Docker, background server or parallel agent run is started (AD-24).

## References

- parent — `_bmad-output/initiative-mindspace/initiative-mindspace.md`, Requirements R11–R12
- architecture — `_bmad-output/initiative-mindspace/architecture-mindspace/architecture-mindspace.md`, AD-7, AD-11, AD-15, AD-16, AD-19, AD-24, AD-30
- architecture — `_bmad-output/initiative-mindspace/architecture-mindspace/architecture-mindspace.md`, Consistency Conventions
- product brief — `_bmad-output/initiative-mindspace/product-brief.md`, section 5
- product brief — `_bmad-output/initiative-mindspace/product-brief.md`, section 6
- project constraints — `CLAUDE.md`, Architecture
- project constraints — `CLAUDE.md`, Android specifics

## Notes

- Decision: 2026-11-27 — this epic owns the server-side proxy host, so the AI and voice epics each own only their provider adapter inside it and share one auth, logging and error contract.
- Assumption: the AI provider is reached through a server-side proxy the team controls, not a vendor SDK embedded in the app — the brief requires a secure server-side AI API integration and forbids embedded keys.
- Open question: which Supabase project and credentials will back the cloud, and does the team already have one provisioned — the AI, voice and sync epics cannot be finished without it.
- Open question: proxy monitoring, alerting and the cost ceiling are not arranged; the runtime, TLS identity, auth mode and route contract are fixed by AD-7 and AD-24, and the operational arrangement is revisited once the Supabase project exists (spine Deferred).
- Decision: 2026-11-30 — **the remote table's columns are snake_case** (`category_id`, `tags`, `was_captured_by_voice`, `updated_at`). The gateway's read path already expected them and the read path is what the migration now declares; the write path gained a camelCase → snake_case mapper that drops `updatedAt`, because the server stamps the remote timestamp (AD-9). No epic had specified the remote schema.
- Decision: 2026-11-30 — **the remote `tags` column is a jsonb array of label strings**, matching the outbox payload's `tagLabels`. The read path had expected `[{label: …}]`, which would have silently dropped every tag on every pull.
- Decision: 2026-11-30 — **the restore triggers the sync epic's drain rather than adding a second import path.** `SyncCoordinator.drainNow()` runs the drain, whose pull is the only code permitted to write a remote row into the local store and which imports each row under its original device-generated id (AD-11, AD-28). `RemoteNoteGateway.remoteNoteIds()` — implemented but previously called by nothing — became the account screen's note count.
- Decision: 2026-11-30 — **the app is gated by an `AuthGate` above `MaterialApp.router`, not by a router `redirect`.** While there is no session the router is never mounted, so a deep link cannot reach a protected screen; the router needs no `redirect` and no `refreshListenable`, and its paths stay declared once and reached by name (AD-6). A build with no cloud configured still shows the notes — local reads never wait on the network (AD-3) — and says plainly that nothing is backed up.
- Decision: 2026-11-30 — **the background drain renews an expired session.** The persisted access token expires, so the reader performs a refresh-token grant and writes the new blob back, which is what makes AD-10's "keeps draining after the process is killed" true in practice. `package:http` only; a failed refresh leaves the entry queued (AD-10's retry semantics).
- Decision: 2026-11-30 — **email confirmation is off** in the project's auth settings, so sign-up returns a session immediately. The app still handles the confirmed path (`email_not_confirmed` asks the person to confirm first).
- State: 2026-11-30 — **built and tested, not fully verified.** 165 Dart tests and 35 Deno tests pass. **Not verified on the phone: sign-up, sign-in, session persistence, the RLS refusal, the restore and the deployed proxy's reachability** — those need a live Supabase project, which does not exist. Everything else is verified on `R58T34N6ARH`: the app runs, the gate and the account screen behave, the merged manifest's permission set is unchanged by the new packages, the release build is silent (AD-17), and the session is written to and read back from Android Keystore-backed secure storage (AD-19). When a project exists, only the `--dart-define` values, the migration application and the function deployment are needed — no code changes.

