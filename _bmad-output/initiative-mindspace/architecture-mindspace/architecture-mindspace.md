---
name: 'mindspace'
type: architecture-spine
purpose: build-substrate
altitude: initiative
paradigm: 'hexagonal (ports and adapters), offline-first read path'
scope: 'The Mindspace Android application — local notes store, offline-first sync, cloud account, AI service layer, voice capture and the design system they all render through.'
status: final
created: '2026-11-27'
updated: '2026-11-29'
binds: ['R1', 'R2', 'R3', 'R4', 'R5', 'R6', 'R7', 'R8', 'R9', 'R10', 'R11', 'R12', 'R13', 'R14', 'R15', 'R16', 'R17', 'R18']
sources:
  - _bmad-output/initiative-mindspace/initiative-mindspace.md
  - _bmad-output/initiative-mindspace/product-brief.md
  - CLAUDE.md
---

# Architecture Spine — Mindspace

## Design Paradigm

Hexagonal (ports and adapters) with an offline-first read path. The domain is pure Dart and knows nothing about Flutter, SQLite, Supabase or any provider. The data layer implements the domain's repository interfaces. The presentation layer depends only on domain use cases.

```mermaid
graph TD
  UI[presentation<br/>widgets · cubits] --> UC[domain<br/>entities · repository interfaces · use cases]
  UC -.implemented by.-> DATA[data<br/>drift local · supabase remote · proxy client · secure storage]
  DI[app<br/>composition root · get_it] --> UI
  DI --> DATA
  UC --> CORE[core<br/>result types · errors · logging facade · config]
  DATA --> CORE
```

Dependencies point inward only. `domain` imports neither `package:flutter` nor any data-layer package.

## Invariants & Rules

### AD-1 — The SDK floor moves before any package is added

- **Binds:** all epics
- **Prevents:** every epic stalling on dependency floors, and a greenfield build starting on a 16-month-old toolchain.
- **Rule:** `pubspec.yaml` declares `sdk: ^3.14.0`; the toolchain is upgraded to Flutter 3.50.1 / Dart 3.14.0 before the first package is added, not mid-epic. The upgrade is one change that moves six files together, so no two of them ever disagree: `pubspec.yaml`, `CLAUDE.md` § Environment, `.metadata`, `android/settings.gradle.kts` (AGP and Kotlin plugin versions), `android/gradle/wrapper/gradle-wrapper.properties` (Gradle version), and the Java target in `android/app/build.gradle.kts`. Flutter 3.50.1's template pins AGP 9.3.1, Gradle 9.5.0 and Kotlin 2.4.20, and AGP 9.x expects JDK 17+, so `sourceCompatibility` and `jvmTarget` move to `JavaVersion.VERSION_17` — the scaffold's `VERSION_11` target does not satisfy it. `flutter pub get` resolves and `dart analyze` is clean before the next package lands. The floor is not discretionary: the pinned set's highest constraint is `flutter >=3.44.0` / `sdk >=3.12.0` (`flutter_quill`, `record`, `go_router`, `speech_to_text`), with `freezed` requiring Dart `>=3.13.0`, so the installed 3.32.8 / 3.8.1 cannot resolve it at all. The six-file atomicity binds every later change to the floor, not only the initial upgrade: any change to `sdk:` in `pubspec.yaml` moves `CLAUDE.md` § Environment, `.metadata`, `android/settings.gradle.kts`, `android/gradle/wrapper/gradle-wrapper.properties` and the Java target in `android/app/build.gradle.kts` in the same commit. A package whose constraint exceeds the current floor is not added; the floor is raised through the six-file change, or the package is replaced. No epic raises the floor unilaterally inside its own scope.

### AD-2 — The local store is drift over sqflite; the domain never names either

- **Binds:** R1, R2, R3, R8, R9, R10, and every epic reading notes
- **Prevents:** two builders picking raw sqflite in one place and drift in another, and the local schema drifting between two access styles.
- **Rule:** the domain defines repository interfaces and entities in pure Dart; the data layer implements them over drift; no screen touches a database directly. `sqlite3_flutter_libs` is EOL (`0.6.0+eol`, a no-op shim) and is never added as a direct dependency; note that `drift_flutter` 0.3.1 still declares `sqlite3_flutter_libs: ^0.6.0+eol` and `sqlcipher_flutter_libs: ^0.7.0+eol` transitively, which is harmless because those versions do nothing. `sqflite` is not a direct dependency — the app reaches SQLite only through drift. `lib/features/*/domain/` imports only `package:mindspace/core/` and Dart SDK libraries; it never imports `package:drift`, `package:sqflite`, `package:supabase_flutter` or `package:flutter`.

### AD-3 — SQLite is the single read source of truth

- **Binds:** R5, R8, R9, R12, C10
- **Prevents:** a screen that renders a spinner while a network request completes, a network-only search path, and the outbox being treated as a side-channel rather than the durable record of pending work.
- **Rule:** every read path resolves from the local database. The network only ever writes *into* the local database, through the outbox drain. Every list surface renders from the same local query, so the home screen and the notes list cannot disagree about what is stored. "No local data yet" is a named, distinct state from "offline" — the first is an empty state, the second is a sync status, and neither is rendered as the other. A proxy response that the user will see — an AI summary, extracted tasks, suggested tags, a key-info extraction — is written into the local database by the proxy client before it is surfaced in any UI state; the UI reads that content back from the local database like any other content and never renders a network response directly. A proposal awaiting approval is written to the local proposals store without an outbox entry; AD-29 governs how approval then produces exactly one note write.

### AD-4 — A local mutation writes the entity and enqueues its outbox entry in one transaction

- **Binds:** R9, R10
- **Prevents:** a note saved but never queued, a queue entry for a write that rolled back, and the sync worker having to guess what changed.
- **Rule:** the repository layer performs the entity write and the outbox enqueue in one transaction. No code path writes an entity without enqueueing; no code path enqueues without writing. A delete enqueues a tombstone entry carrying the note id and the delete timestamp; the note row is removed locally, and the tombstone is what propagates the deletion to the cloud.

### AD-5 — The local schema is owned by one epic and one place

- **Binds:** R1, R2, R3, R5, R8, R9, and the migrations of every epic
- **Prevents:** two epics adding tables in separate migrations with a version-ordering conflict, and a migration only one builder knows how to run.
- **Rule:** the notes epic owns the schema, including the outbox and semantic index tables. Every later epic's storage needs arrive as a request to that owner. No other epic adds a table. Migrations are append-only and never edited once merged; each takes exactly one version step; an upgrade test opens the previous schema version, applies the migration, and asserts existing rows survive. A schema request from a later epic is a written artifact naming the table, the columns, their types and the access pattern, filed with the schema owner before the requesting epic's first story is planned. The schema owner must satisfy an approved request in its next append-only migration step; a request filed before the owner epic is closed is honoured inside that epic. If the owner epic is already closed, satisfying the request requires a new migration step in the owner's schema — the append-only rule is never violated by adding a step, only by editing a merged one.

### AD-6 — State management is BLoC/Cubit for the whole app

- **Binds:** R13, R14, R17, all presentation code
- **Prevents:** a feature built on `ChangeNotifier` beside features built on Cubit, and two builders reaching for different state idioms in the same epic.
- **Rule:** one Cubit per screen-sized concern. States are sealed classes with exhaustive `switch`; no `setState`-driven business logic; no second state-management package. `freezed` and `build_runner` are the only generators; generated output is written beside its source and committed to version control, never hand-edited.

### AD-7 — Provider calls go through one server-side proxy

- **Binds:** R4, R5, R6, C1, C5
- **Prevents:** a provider key or SDK embedded in the Flutter app, two independent proxy hosts with different auth and logging rules, and note content leaving the device by a route that never sees the logging policy.
- **Rule:** the proxy host owns routing, auth forwarding, request-logging policy and error shape. Each provider adapter inside it is owned by the epic that uses it. The app holds only the proxy base URL, from `--dart-define`. The proxy contract is one route table shared by every adapter: each route names a method, a path, its request and response shape, and its timeout. Every route returns the same error envelope — `{ "error": { "code": <string>, "message": <string>, "retryable": <bool> } }` — and every route verifies the caller's Supabase JWT before dispatch. The host logs route, status and duration only; request and response bodies are never logged, for JSON routes and for multipart audio routes alike. The cloud epic ships the host with route scaffolding and one stub route per adapter before the AI and voice epics begin, so neither adapter epic waits on the host being finished. A stub route returns the standard error envelope with `code` set to `NOT_IMPLEMENTED` and `retryable` false; it never returns HTTP 200 with a body that could be mistaken for a provider result. The client treats `NOT_IMPLEMENTED` as a typed `AiProviderException` or `SpeechProviderException` (AD-18) and never renders a proposal from a non-200 response. A stub route is never reachable from a shipped UI surface, per AD-22.

### AD-8 — Every AI result is a proposal, and applying one is an ordinary local write

- **Binds:** R4, R5, C10
- **Prevents:** an AI result mutating a note without the user seeing it, a second write path bypassing the outbox, and the outbox and the AI layer disagreeing about who owns a note's content.
- **Rule:** AI output is held as a pending proposal. Approval converts it into an ordinary local write that enqueues an outbox entry like any other. The proposal itself carries no persisted identity and no outbox entry, and approval produces exactly one note write keyed on the note id — AD-29 pins both.

### AD-9 — Conflict resolution keeps both versions and records the resolution

- **Binds:** R10
- **Prevents:** a note's content disappearing because two devices edited it, and a resolution the user cannot see.
- **Rule:** a conflict is detected when the remote row's `updated_at` is later than the `updated_at` the device last saw, and the remote content differs from the local content. The device records the remote `updated_at` it last reconciled for each note in a notes-owned `sync_state` table (`note_sync_state`: note id primary key, `last_seen_remote_updated_at`, `last_synced_at`). The remote `updated_at` is assigned by the database server, never by the device clock, so that the comparison in the detection rule is between two server-stamped values; the device's own edit timestamp is a separate column and is not used for conflict detection. The resolver writes the surviving version to the live note and retains the other version in a `conflicts` table owned by the notes epic under AD-5, carrying the note id, both versions, both timestamps and the resolution taken. The retained copy is user-visible — the sync status surfaces a conflict count, and the note detail shows the retained version for review. The app tells the user which version won and that a conflict occurred. Last-write-wins is a documented fallback for a case where a merge is impossible, never a silent drop, and a fallback is recorded in the `conflicts` table like any other resolution.

### AD-10 — The sync drain is idempotent and resumable

- **Binds:** R9, R10
- **Prevents:** a duplicated note in the cloud after a retry, a drain that resumes from the wrong point, and the UI blocking on a drain in progress.
- **Rule:** the drain claims an outbox entry, performs one idempotent remote write keyed on the entry id, and marks it done. A failed entry stays claimable and is retried without duplicating its effect. The drain runs as a WorkManager job, triggered by connectivity change, by app resume and by a periodic interval, so it continues after the app process is killed on Android 14. A pending outbox entry is durable in SQLite and survives process death by construction. The background substrate is `workmanager` 0.10.10 over `workmanager_android` 0.10.9, whose `minSdkVersion` is 23 and which adds no custom `Application` subclass to the host. The one host-side decision it does force is the foreground-service type: `dataSync` is opt-in via `workmanager.enableDataSyncForegroundService=true`, and enabling it swaps in a manifest that carries `FOREGROUND_SERVICE_DATA_SYNC`, which Google Play treats as a special type requiring a declaration form and a demonstration video. The drain does not need a long-running foreground service to meet its requirements — a periodic worker that claims and drains the queue satisfies them — so the `dataSync` type stays off unless a later requirement proves an expedited worker necessary.

### AD-11 — Ids are device-generated, globally unique, and identical on device and in the cloud

- **Binds:** R1, R9, R10, R11, R12
- **Prevents:** two devices minting the same id for different notes, an id reassigned on sync, and a restore that maps rows to the wrong notes.
- **Rule:** every note carries a device-generated UUIDv7 primary key. The cloud stores it verbatim and never generates a competing id. On sign-in the client enumerates the user's remote notes by id and imports each under its original id, so a restore repopulates the same id space the device used before. Because AD-19 disables Android auto-backup, the Supabase mirror is the only restore source — a note not in the mirror is not restored.

### AD-12 — The voice transcript is saved through the ordinary note path

- **Binds:** R6, R7, R1, R2, R3
- **Prevents:** a separate voice-note store, a note that syncs differently from a typed one, and a transcript reaching the notes table by a path that skips the outbox.
- **Rule:** the confirmed transcript is written by the ordinary create-note use case, which enqueues an outbox entry like any other write. The unconfirmed transcript is held in memory by the voice feature's cubit state and is never written to disk, to a temp file or to a database before the user confirms it. Only the confirmed transcript enters the ordinary note write. If the voice feature later needs durable drafts, it files a schema request under AD-5; it does not add its own table.

### AD-13 — The design system is one token set consumed through the theme

- **Binds:** R13, R14, R15, R16, C8, C9
- **Prevents:** a light theme and a dark theme drifting apart, the creator credit styled differently in the splash than in About, and hardcoded colours and paddings accumulating per screen.
- **Rule:** colour, type, spacing and motion are named tokens resolved from `ThemeData`. The token source is one `ThemeExtension` on `ThemeData` — `MindspaceTokens` — holding colour, spacing, radius, elevation and motion values, so there is exactly one token set rather than two behind one name. No widget hardcodes a colour, a font size or a padding value. Exactly one `ThemeExtension` type exists in the app: `MindspaceTokens`. No feature module declares its own `ThemeExtension` and no feature module registers a type with `ThemeData.extensions`. A feature that needs a value beyond `MindspaceTokens` adds a named field to `MindspaceTokens`; it does not add a second extension. A test asserts the registered `ThemeExtension` instances are exactly the `MindspaceTokens` ones, so a second extension fails the suite.

### AD-14 — The creator signature is rendered by the native launch theme

- **Binds:** R15, R16, C8, C9
- **Prevents:** a signature that never appears because Flutter's first frame beat it, a delay added purely to make the splash visible, and a Flutter widget faking a native splash.
- **Rule:** the exact credit string `Designed & Built by Prize` is rendered by the native launch theme. Two mechanisms carry it, because Android changed how the launch screen is drawn: below API 31 the theme's `android:windowBackground` shows `drawable/launch_background.xml` (and `drawable-v21/`, `drawable-night/`), whose layer-list carries the mark and the credit as a text item; from API 31 the system draws its own splash screen and ignores `windowBackground`, so `values-v31/styles.xml` and `values-night-v31/styles.xml` declare `android:windowSplashScreenBackground`, `android:windowSplashScreenAnimatedIcon` (the mark) and `android:windowSplashScreenBrandingImage` (the credit, as `drawable/splash_credit.png` and its `drawable-night-v24/` variant). Both paths are required: the target device runs Android 14 and only ever takes the API 31 path, but the pre-31 path must still carry the credit. The Flutter side contributes nothing to the splash. The app launches immediately — no artificial delay. No other creator name, personal name or studio brand appears in the splash or in the About section.

### AD-15 — Compile-time configuration enters through `--dart-define` only

- **Binds:** C1, R11, R4, R6
- **Prevents:** a Supabase service-role key or a provider key landing in a Dart constant, and a second config path appearing for the same value.
- **Rule:** a single config module reads `String.fromEnvironment` for the Supabase URL, anon key and proxy base URL. Genuine secrets stay server-side and are never supplied via `--dart-define`. The config module lives at `core/config.dart` and is the only file in `lib/` that calls `String.fromEnvironment`. Every other module reads configuration through `core/config.dart`'s typed getters; no feature module reads `String.fromEnvironment` directly, for any value.

### AD-16 — Remote data is protected by Row Level Security keyed on the authenticated user id

- **Binds:** R11, R12, C3
- **Prevents:** a cross-user read that the client merely chose not to make, and a security claim resting on client behaviour.
- **Rule:** every remote table carries a user id column with an RLS policy restricting select, insert, update and delete to that user's rows. A policy is verified by the server refusing a cross-user request, not by the client hiding it.

### AD-17 — All logging goes through one redaction layer

- **Binds:** C2, R1, R2, R3, R4, R5, R6
- **Prevents:** two builders adding a `print` of a note body in one epic and a `debugPrint` of a token in another, and a crash reporter shipping note text to a third party.
- **Rule:** all logging goes through one logging facade taking structured, non-content fields. No call site anywhere — including outside the facade — emits a note body, an auth token or a transcript by `print`, `debugPrint`, `log` or a crash reporter. The facade emits to logcat in debug builds and to nothing in release builds; a release build ships no log sink and no crash reporter that transmits content off-device. The permitted structured fields are: route name, operation name, error kind from the AD-18 taxonomy, duration, and a count.

### AD-18 — Errors crossing a layer boundary are typed and recoverable

- **Binds:** C10, R13, R14, and every error state the UI renders
- **Prevents:** two builders inventing incompatible error shapes, a failure rendering as a blank screen, and an error swallowed so the user sees no explanation.
- **Rule:** domain and data layers throw named exception types; the presentation layer maps them to typed states that render an explicit loading, empty or error surface with a way forward. No bare `catch (e)`, no swallowed errors. The failure taxonomy is fixed in `core/`, which exports exactly one canonical type per kind, and every epic imports it rather than declaring its own:

| Kind | Canonical type | Canonical UI state |
| --- | --- | --- |
| Storage read/write failure | `StorageException` | error surface with retry |
| Schema migration failure | `MigrationException` | blocking error surface, no retry |
| Remote request failed | `NetworkException` | error surface with retry |
| Remote rejected the request | `ApiException` | error surface naming the rejection |
| Not signed in | `AuthRequiredException` | redirect to sign-in |
| Session expired | `SessionExpiredException` | redirect to sign-in, preserving local data |
| Permission denied | `PermissionDeniedException` | permission rationale surface |
| AI provider failed | `AiProviderException` | error surface with retry |
| Speech provider failed | `SpeechProviderException` | error surface with retry |
| Conflict awaiting resolution | `SyncConflictException` | conflict notice surface |

### AD-19 — The app declares only the permissions it uses, and holds its secrets in the Keystore

- **Binds:** C1, C4, C6, R7, R11
- **Prevents:** a permission granted for a feature that was never built, an exported component reachable by another app, and a session token in plain preferences.
- **Rule:** `INTERNET` and `RECORD_AUDIO` are declared only where a feature needs them. `android:exported="false"` on every component that is not a launcher entry. `android:allowBackup="false"` on `<application>` — otherwise auto-backup throws `java.security.InvalidKeyException: Failed to unwrap key`. Session tokens live in `flutter_secure_storage`, which since v10 stores the key in AndroidKeyStore and encrypts with its own cipher implementations (default: RSA-OAEP key cipher `RSA/ECB/OAEPWithSHA-256AndMGF1Padding`, AES-GCM storage cipher `AES/GCM/NoPadding`); `encryptedSharedPreferences` is deprecated and unused. This is a configuration obligation, not a package default: `supabase_flutter` 2.18.3 defaults its session `LocalStorage` to `shared_preferences`, so the cloud epic must construct the `SupabaseClient` with an explicit `flutter_secure_storage`-backed `LocalStorage` — a client built with the default writes access and refresh tokens to plain preferences, which is the thing this rule prevents. The app's own manifest is the minimum it declares, but plugin manifests merge in their own permissions: `workmanager_android` 0.10.9 contributes `POST_NOTIFICATIONS`, `FOREGROUND_SERVICE` and `FOREGROUND_SERVICE_SHORT_SERVICE`, so the merged manifest — not the app manifest — is what the permission audit reads. That audit runs as part of the AD-25 release gate, over the merged manifest of the release build variant, and its expected permission set is asserted in a test.

### AD-20 — The build targets the phone's real ABI set and the real device profile

- **Binds:** C6, C7, R18
- **Prevents:** an app that installs but runs with broken native libraries on a 32-bit device, a custom `abiFilters` list that conflicts with Flutter's, and an optimisation pass tuned for a machine the app never runs on.
- **Rule:** `build.gradle.kts` sets no custom `abiFilters`. Flutter 3.35+ sets `abiFilters` itself to `armeabi-v7a`, `arm64-v8a` and `x86_64` for non-debuggable builds; `x86` (32-bit) is excluded because Flutter ships no x86 native library. A `defaultConfig` list is preserved by Flutter, but a `buildTypes` or `productFlavors` list is not reliably preserved, so the invariant is that the project declares none — `armeabi-v7a` is already in Flutter's default set, which is what the 32-bit target device needs. Verification runs on the physical device `R58T34N6ARH` (Samsung SM-A135F, Android 14, API 34, `android-arm`). The Gradle JVM heap in `android/gradle.properties` is `-Xmx2G -XX:MaxMetaspaceSize=1G` per AD-24.

### AD-21 — No user-facing text claims an encryption the app does not provide

- **Binds:** C3, R16
- **Prevents:** four epics each adding a line of About or marketing copy that asserts "end-to-end encrypted", with none of them owning the claim.
- **Rule:** the app provides transport encryption (HTTPS) and server-enforced access control (AD-16). It does not provide end-to-end encryption of note content. No string in `lib/` may assert end-to-end encryption of note content, and none may assert it in any language. The About section states plainly where a user's notes live and that the cloud service can read them.

### AD-22 — A feature is called working only after it is verified on the phone

- **Binds:** C10, R18
- **Prevents:** a feature presented as working because it compiles, and placeholder data behind a real repository interface passing for an implementation.
- **Rule:** no feature is reported as working until it has been exercised on `R58T34N6ARH` and observed working there. Placeholder data exists only in `test/` and `integration_test/`; a `lib/` type named other than a `Fake*` returns no fabricated content, and a repository returns either real stored data or a typed failure from AD-18. An unimplemented feature surfaces the loading or error state, never a plausible-looking placeholder. No feature ships behind a feature flag: a feature is either in the build and working, or absent from the UI entirely. There is no half-built surface a user can reach.

### AD-23 — The design system meets an accessibility floor

- **Binds:** R14, R13, R15
- **Prevents:** a premium-looking theme that is unreadable for a user with low vision or an imprecise motor, and each epic choosing its own contrast treatment.
- **Rule:** every foreground/background pair in both themes meets WCAG 2.2 AA contrast — 4.5:1 for body text and 3:1 for large text and meaningful graphics. Interactive targets are at least 48×48 dp. Every icon-only control carries a semantic label. A theme validation test asserts the contrast ratios, so a token change that breaks one fails the suite rather than shipping.

### AD-24 — The deployment and operations envelope is fixed

- **Binds:** C5, C7, R11, R4, R6, R18
- **Prevents:** a proxy that exists only as an intent, a deployment choice made ad hoc by each epic, and a build loop that exceeds the developer's machine.
- **Rule:** the server-side proxy is a single deployable owned by the cloud account epic, deployed to the Supabase project's edge runtime, reachable only over TLS, and verifying the caller's Supabase JWT on every route per AD-7. Its provider keys live in the deployment environment and never in the repository. The build loop runs one build at a time with hot reload preferred over rebuilds; the whole `org.gradle.jvmargs` line in `android/gradle.properties` is replaced with `-Xmx2G -XX:MaxMetaspaceSize=1G -XX:ReservedCodeCacheSize=512m -XX:+HeapDumpOnOutOfMemoryError` — the template's `-Xmx8G -XX:MaxMetaspaceSize=4G` asks for more than the 8 GB host has physically, and changing only the heap number would leave the 4 GB metaspace in place. No Docker, no background server and no parallel agent runs.

### AD-25 — The release gate is measurable

- **Binds:** R18, C10, C7
- **Prevents:** a release cut on "it felt fine", and an optimisation pass with no threshold to pass.
- **Rule:** a release candidate passes when `dart analyze --fatal-infos` is clean, `flutter test` passes, the whole tracer path is walked on `R58T34N6ARH` in a release build, and the app holds a 60 fps frame budget on that device for the note list, the note editor and the home screen — measured over a 30-second scroll, with no frame exceeding 32 ms. Any crash during the walk fails the gate.

### AD-26 — The outbox claim is one atomic conditional update, and the drain is single-flight

- **Binds:** R9, R10
- **Prevents:** two drains claiming the same entry and writing it twice or overwriting a newer payload with a stale one, and a drain that writes an entry it never claimed.
- **Rule:** claiming an outbox entry is one atomic statement — `UPDATE outbox SET state='claimed', claimed_at=?, claimed_by=? WHERE id=? AND state='pending'` — executed inside the same transaction that reads the entry's payload, and it affects exactly one row or the entry is not claimed. A drain that fails to claim an entry moves on to the next; it never writes an entry it did not claim. At most one drain runs at a time per process: the in-app connectivity and resume triggers, and the WorkManager periodic worker, obtain the same process-wide mutex (or the same WorkManager unique-work name, `ExistingWorkPolicy.KEEP`) before entering the drain loop. `claimed_by` is the owning drain id, so a drain that dies mid-claim leaves the entry claimable again after a lease timeout.

### AD-27 — A tombstone outranks any remote row for the same note id

- **Binds:** R9, R10, R8
- **Prevents:** a note the user deleted reappearing on the device, and a deletion silently lost because a remote row was applied over it.
- **Rule:** a note id that has a pending tombstone in the outbox is never resurrected by the drain: before applying a remote row, the drain checks for a pending tombstone for that note id inside the same transaction that applies the row; if one exists, the remote row is discarded, the tombstone remains queued, and the local note stays deleted. A remote row that arrives for a note id the device has tombstoned *and already drained* is treated as a conflict under AD-9 with the tombstone as the surviving version, recorded in the `conflicts` table — never as a silent re-creation. The `conflicts` table carries a `resolution_kind` distinguishing `content` from `delete_vs_update`.

### AD-28 — Cross-epic storage access is through a named port owned by the schema owner

- **Binds:** R1, R2, R3, R5, R8, R9, R10
- **Prevents:** two writers on one notes-owned table, a second epic adding its own table in violation of AD-5, and a drift database split across two files that disagree about the same rows.
- **Rule:** the notes epic exposes the only write ports onto its tables: `NoteStore`, `OutboxStore` and `ConflictStore`. The sync epic's drain and conflict resolver depend on those ports and hold no drift references to notes-owned tables; `features/sync/data/` contains no `@DriftDatabase` and no table definition. A later epic that needs storage submits a named port request to the notes epic naming the table, the columns and the access pattern, and the notes epic adds the table and the port in one migration. Until the port exists, the requesting epic's feature is absent from the UI per AD-22 — it does not add its own table.

### AD-29 — A proposal is not an entity; approval is exactly one note write with one outbox entry

- **Binds:** R4, R5, R9
- **Prevents:** a remote write the server cannot map to a note, a second approval producing a second note, and a proposal replayed after a process restart.
- **Rule:** a `Proposal` is presentation state, not a persisted entity with its own identity: it carries no id that is ever written to the cloud and no outbox entry. Approval calls the notes epic's ordinary create-note or update-note use case. The resulting outbox entry is keyed on the *note* id and is indistinguishable from a typed-note write — the cloud sees one note with one id, one version. Approval is idempotent: approving a proposal whose target note already carries the proposed content performs no write and enqueues no entry. A proposal that has been approved or dismissed is removed from the pending set; a proposal is never replayed after a process restart.

### AD-30 — The proxy never mints, assigns or echoes a domain entity id

- **Binds:** R4, R5, R6, R11, R9
- **Prevents:** a persisted entity carrying a server-minted id instead of a device UUIDv7, and two adapters echoing different ids so the remote payloads disagree.
- **Rule:** no route on the proxy returns an id that the client will persist as a domain entity's identity. Routes that operate on a client-owned entity take the client-supplied note id as an opaque path or body value, echo it back unchanged if the response needs it, and never generate a replacement. The proxy's success envelope contains only content — no identifier of the client's domain — and the one id it echoes is the client's own, byte-for-byte. Any id the proxy generates for its own use (request id, job id) is namespaced so it can never collide with a UUIDv7 and is never persisted in the local database. All client-persisted domain ids are device-generated UUIDv7 per AD-11.

## Consistency Conventions

| Concern | Convention |
| --- | --- |
| Naming (entities, files, interfaces, events) | `snake_case` files, `PascalCase` types, `camelCase` members, `SCREAMING_SNAKE_CASE` top-level constants. Entities are named for the domain thing, not the storage row. |
| Data & formats (ids, dates, error shapes, envelopes) | Note id is a UUIDv7 string, generated on the device, identical on device and cloud. Timestamps are UTC ISO-8601 strings. Rich-text content is stored in one declared format, chosen with the notes epic. Named exception types per failure kind; no error strings cross a layer as free text. |
| State & cross-cutting (mutation, errors, logging, config, auth) | Mutations flow through the repository, never around it. All logging through the one facade. Config through one module reading `--dart-define`. Auth state owned by one cubit at the app level; the session token lives only in secure storage. |
| Package imports | `dart:` → external `package:` → internal `package:`. Cross-layer and cross-feature imports always use `package:` paths, never relative ones. |
| Immutability | `final` over `var`, `const` constructors where all fields are final, `copyWith()` on state classes. No in-place mutation of a shared collection. |
| Localisation | Every user-facing string is declared in an ARB file under `lib/l10n/` and read through generated `AppLocalizations`. No user-facing string is hardcoded in a widget. English is the only locale shipped; the seam exists so a second locale is additive. |
| Shared domain entities | `Note`, `Category`, `Tag`, `Task` and `OutboxEntry` are single shared domain types, defined once in the owning feature's `domain/` and imported by every other feature that needs them. A feature does not declare its own copy of a shared entity. `Note` and `Category` are owned by the notes epic; `Task` by the AI epic; `OutboxEntry` by the sync epic but shaped by the notes epic under AD-5. `Proposal` is not among them — per AD-29 it is presentation state with no persisted identity, so no epic declares one as a shared domain entity. |

## Stack

| Name | Version |
| --- | --- |
| Flutter SDK | 3.50.1 |
| Dart SDK | 3.14.0 |
| flutter_bloc | 9.1.2 |
| drift | 2.35.4 |
| drift_flutter | 0.3.1 |
| sqlite3 | 3.9.2 |
| sqflite | 2.4.6 |
| supabase_flutter | 2.18.3 |
| flutter_secure_storage | 11.2.0 |
| connectivity_plus | 7.3.2 |
| go_router | 18.1.4 |
| get_it | 9.3.0 |
| flutter_quill | 11.6.0 |
| quill_native_bridge | 11.2.0 |
| record | 7.2.0 |
| speech_to_text | 7.5.0 |
| path_provider | 2.1.6 |
| build_runner | 2.17.1 |
| freezed | 4.0.3 |
| json_serializable | 6.15.2 |
| flutter_lints | 6.0.0 |
| flutter_localizations | SDK-pinned (ships with Flutter 3.50.1) |
| intl | pinned by flutter_localizations |
| workmanager | 0.10.10 |
| Android minSdk | 24 |
| Android target device | Samsung SM-A135F · Android 14 (API 34) · `android-arm` |

Every version verified against pub.dev on 2026-11-28. `sqlite3_flutter_libs` is never a direct dependency — it is EOL (`0.6.0+eol`, does nothing) and `sqlite3` v3.9.2 ships `armv7a` (armeabi-v7a) natively via Dart hooks and native assets, so the historical arm32 blocker no longer applies. It appears in the resolved graph only as `drift_flutter`'s no-op transitive dependency, which is harmless. `connectivity_plus` 7.3.2 requires AGP >= 8.12.1 and Gradle wrapper >= 8.13; the AD-1 toolchain bump satisfies both.

Pinned packages and the rule that governs each, so a version is never a free variable:

| Package | Governed by | What the rule settles |
| --- | --- | --- |
| `supabase_flutter` | AD-15, AD-16 | URL and anon key come from `--dart-define`; RLS is enforced server-side, never relied on client-side |
| `connectivity_plus` | AD-10 | supplies the connectivity signal that triggers the WorkManager drain; it never gates a read |
| `go_router` | AD-6 | the only router; route paths are declared once and screens are reached by name, never by hand-built strings |
| `record` | AD-12 | the only audio recorder; records to a temp file the transcript pipeline consumes and then deletes |
| `path_provider` | AD-12 | supplies the temp directory the recorder writes into, so the recorder never hardcodes a path |
| `sqflite` | AD-2 | not a direct dependency; reached only through drift |
| `freezed`, `build_runner`, `json_serializable` | AD-6 | the only generators; output is written beside its source and committed, never hand-edited |
| `flutter_lints` | AD-18, AD-22 | the lint set the analyze gate runs; a bare `catch` or a `print` of content fails it |
| `flutter_localizations`, `intl` | Localisation convention | the only mechanism for user-facing strings |
| `workmanager` | AD-10 | the only execution substrate for the background drain; its `dataSync` foreground-service type stays off because Play treats it as a special type |

## Structural Seed

```text
lib/
  app/           # entry point, router, composition root (get_it), theme wiring
  core/          # result types, named errors (AD-18), logging facade, config, constants
  design_system/ # MindspaceTokens ThemeExtension, typography, spacing, theme data, widgets
  features/
    notes/       # domain · data · presentation  — owns Note, Category, Tag, the local schema
    ai/          # domain · data (proxy client) · presentation  — owns Task, Proposal
    voice/       # domain · data · presentation
    auth/        # domain · data · presentation
    sync/        # domain · data (outbox drain, conflict resolver)  — owns OutboxEntry
    home/        # presentation — the home screen
    about/       # presentation — the About section
  data/          # shared local db (drift), secure storage, connectivity
  l10n/          # ARB files and generated AppLocalizations
server/          # the server-side AI and speech proxy — a separate deployable, not part of lib/
```

```mermaid
graph LR
  subgraph device[Android device]
    UI[presentation] --> DOM[domain]
    DOM --> LOCAL[(SQLite<br/>notes · outbox · index)]
    DOM --> PROXY[proxy client]
    LOCAL --> DRAIN[outbox drain]
    DRAIN --> SBX[Supabase<br/>auth · postgres + RLS]
    PROXY --> SP[server-side proxy]
    SP --> AI[AI provider]
    SP --> STT[speech-to-text]
  end
```

Deployment and environments: the app is distributed as a signed Android release build; the server-side proxy is a separate deployable owned by the cloud account epic. The local database is the only store the app reads from.

## Capability → Architecture Map

| Capability / Area | Lives in | Governed by |
| --- | --- | --- |
| R1, R2 — note CRUD, rich text, categories, tags, flags | `features/notes` | AD-2, AD-11 |
| R3 — search, filter, sort | `features/notes` | AD-2, AD-3, AD-5 |
| R4 — AI summarize, tasks, key info, tag proposals | `features/ai` | AD-3, AD-7, AD-8, AD-15, AD-29, AD-30 |
| R5 — semantic search | `features/ai` | AD-3, AD-5, AD-7, AD-28, AD-30 |
| R6 — record, transcribe, edit, save | `features/voice` | AD-7, AD-12, AD-19, AD-30 |
| R7 — microphone permission | `features/voice` | AD-18, AD-19 |
| R8 — offline read and write | `features/notes`, `data` | AD-3, AD-4, AD-27, AD-28 |
| R9 — outbox queue and drain | `features/sync` | AD-4, AD-5, AD-10, AD-26, AD-27, AD-28, AD-29, AD-30 |
| R10 — conflict resolution | `features/sync` | AD-9, AD-11, AD-26, AD-27, AD-28 |
| R11, R12 — sign-in, RLS, restore | `features/auth`, `server/` | AD-7, AD-11, AD-15, AD-16, AD-19, AD-24 |
| R13 — home screen | `features/home`, `design_system` | AD-6, AD-13, AD-18, AD-23 |
| R14 — design system, light/dark, states | `design_system` | AD-13, AD-18, AD-23 |
| R15 — native splash signature | `android/` launch theme | AD-14, AD-23 |
| R16 — About section signature | `features/about`, `design_system` | AD-13, AD-14, AD-21 |
| R17 — real data, no mock content | all presentation | AD-3, AD-8, AD-13, AD-22 |
| R18 — on-device stability, release signing | `android/`, all features | AD-19, AD-20, AD-22, AD-24 |

## Deferred

| Deferred decision | Why it can wait | Revisit when | Settled by |
| --- | --- | --- | --- |
| Rich-text editor interaction model and storage format (flutter_quill delta JSON vs Markdown vs HTML) | flutter_quill 11.6.0 is the leading candidate and its Android bridge is verified arm32-safe — `quill_native_bridge_android` 0.0.2 declares `minSdk = 21` and ships pure Kotlin with no native binaries and no `abiFilters`, so it inherits Flutter's default ABI set and cannot exclude `armeabi-v7a`. The choice still binds to the note schema | **before the notes epic's first migration is written** — the note body column type is chosen in that migration and is not revisited afterwards | epic-notes, first migration |
| Semantic search mechanism — provider embeddings via the proxy vs a local on-device model | The device is 32-bit arm with limited RAM, so a local embedding model has a real cost | the AI epic is refined | epic-ai-intelligence |
| Full-text search mechanism (FTS5 vs LIKE) and the index's storage layout | The constraint that the index is owned by the notes epic and queried locally is fixed here | the notes epic is refined | epic-notes |
| Proxy monitoring, alerting and cost ceiling | The proxy's runtime, TLS identity, auth mode and route contract are fixed by AD-7 and AD-24; only the operational monitoring arrangement is open | the Supabase project exists | epic-cloud-account |
| Release signing keystore storage and backup location, and the release pipeline | The constraint is fixed (a real key, never the debug key, never committed); the operational arrangement needs a human decision | before the first release build | epic-device-hardening |
| The application id string and launcher icon | A `com.example` id and the default Flutter icon both contradict the product, but the exact string is a naming decision | the foundation epic is refined | epic-app-foundation |
| Sync conflict arbitration — whether the user resolves or the app chooses | AD-9 fixes the detection rule, the storage and visibility of both versions and the notification; who *decides* the survivor is a product question the brief leaves open. The `conflicts` table shape it depends on belongs to the notes epic, which ships earlier | before the notes epic is refined | epic-offline-sync |
| Test strategy per layer, and the coverage threshold per layer | The ECC project rule targets 80%+ line coverage on business logic; how that maps onto this app's layers is a story-level call | the notes epic is refined | epic-notes |
| Delete-vs-edit conflict policy - how a remote tombstone interacts with a locally edited note | AD-4 defines the tombstone and AD-9 defines detection on `updated_at` and content difference, but neither composes them into a stated outcome | before the sync epic is refined | epic-offline-sync |
| Push notifications and background reminders | Out of scope for this initiative — the brief asks for none, and a notification surface would need its own permission model | if a future initiative asks for reminders | — |

## Not Governed by This Spine

Two of the initiative's constraints are process constraints rather than architectural ones, and are governed elsewhere by design:

- **C11** — requirements, architecture, planning, implementation and testing follow the installed BMAD skills. Governed by the BMAD workflow itself, not by any AD.
- **C12** — existing code is preserved, unrelated Windows processes are never terminated, project files are never deleted without justification. Governed by `CLAUDE.md` § Environment and the operating practice around it, not by any AD.

## Open Questions

- Which Supabase project and credentials back the cloud, and does the team already have one provisioned? The cloud, sync, AI and voice epics cannot be finished without it.
- Is the AI assistant a chat surface over the note collection or a set of per-note actions? The brief lists both capabilities and does not say which shape the assistant takes; R13 names an "AI assistant" entry on the home screen, so the shape is not merely cosmetic.
- `speech_to_text` on-device recognition depends on Google Speech Services being present and enabled on the device, and on a per-language offline speech pack that is not installed by default on many devices. On a stock Samsung SM-A135F this is a real risk for a voice-first offline-first app. Whether the offline pack is present is a device state to verify on hardware, not a package property.
