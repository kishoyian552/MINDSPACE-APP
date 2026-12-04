# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project

**Mindspace** — *Your mind, organised.* A professional, offline-first, AI-powered personal knowledge management Android app.

The product brief lives in `_bmad-output/` (created by BMAD) and this file. This repo is currently a **fresh Flutter scaffold** (`flutter101`, package name `com.example.flutter101`) with BMAD installed but **no implementation work started**. Expect to rename the package/applicationId to a Mindspace id early in Milestone 4.

### Feature scope

- **Notes** — CRUD, rich-text editing, categories, tags, favourites, pinning, archiving, search/filter/sort.
- **AI** — summarize, extract actionable tasks, identify key info, suggest tags, semantic natural-language search. AI output is **always proposed for user review/approval**, never applied silently.
- **Voice** — record/dictate, speech-to-text, editable transcript before saving, explicit mic permission handling.
- **Offline-first** — SQLite is the source of truth for reads. Local writes work with no network. Changes queue for sync; sync resumes when connectivity returns; conflicts are resolved without data loss.
- **Cloud** — Supabase auth + Postgres, Row Level Security, secure local storage, Android Keystore-backed key protection where supported, cloud backup/sync.

### Non-negotiable constraints

- Never hardcode Supabase keys or AI provider secrets in Dart. Use `--dart-define` for config values and a server-side proxy for genuine secrets.
- Never log note content, tokens, or transcript text — including in `print`/`debugPrint` and crash reports.
- Never claim end-to-end encryption unless it is genuinely implemented end to end.
- No fake/stub implementations presented as working features. If something is unimplemented, say so.
- Session tokens must live in `flutter_secure_storage`. This is a configuration obligation, not a package default: `supabase_flutter` 2.18.3 defaults its session `LocalStorage` to `shared_preferences`, so the `SupabaseClient` must be constructed with an explicit `flutter_secure_storage`-backed `LocalStorage` (AD-19).

### Creator signature

A creator acknowledgement reading exactly **"Designed & Built by Prize"** must appear:
- On the **Android native splash screen**, during real app startup (not a Flutter widget faking it, not a web preview). Mindspace branding stays dominant; the signature is elegant, animated in, and positioned near the bottom. It must respect light/dark themes.
- In the **About section** of the app.

Do not use the full name, and do not invent a company/studio brand. Do not add artificial delays to show the splash.

## BMAD Method — mandatory workflow

BMAD is installed in the **v7-era layout**. There are two halves and both matter:

- **`_bmad/`** — the runtime the skills call into: `scripts/` (`render_skill.py`, `resolve_config.py`, `memlog.py`, `config_utils.py`), `render/` (rendered workflow output), `_config/` (manifests), `config.toml`.
- **`.agents/skills/`** — the 32 installed skills (see below). This is where the *workflow logic* lives.

`_bmad/config.toml` still records `6.12.4` from the earlier `npx bmad-method install`; the skills were installed separately and are **v7-era** (they include `bmad-agent-po`, `bmad-shard-pro`, `bmod-*`). Trust the skill files in `.agents/skills/`, not the `_bmad` version string.

### Invoking a skill — always via the renderer

Skills are **templates**, not plain markdown. Their `SKILL.md` contains unresolved `{{ }}` placeholders that must be rendered against project config before use. **Never read a skill's `SKILL.md` directly as instructions** — render it first:

```bash
uv run --no-cache "{project-root}/_bmad/scripts/render_skill.py" \
  --project-root "{project-root}" \
  --skill "{project-root}/.agents/skills/<skill-name>"
```

This prints a path to a rendered `workflow.md`. **Read that file in full and follow it.** The renderer is the only supported entry point — reading raw `SKILL.md` gives you unresolved templates and wrong guidance.

`uv 0.13.9` is installed and required (all BMAD scripts run through `uv run --no-cache`).

### Installed skills (`.agents/skills/`, 32)

**Method / delivery** — `bmad` (advisor; setup, migrate, initiative switching), `bmad-agent-po` (Sofia, Product Owner: requirements → tickets), `bmad-agent-analyst` (Mary), `bmad-agent-pm` (John), `bmad-agent-architect` (Winston), `bmad-agent-ux-designer` (Sally), `bmad-agent-dev` (Amelia), `bmad-architecture`, `bmad-ux`, `bmad-build`, `bmad-build-auto`, `bmad-code-review`, `bmad-qa-generate-e2e-tests`, `bmad-retrospective`, `bmad-walkthrough`, `bmad-project-context`.

**Core tools** — `bmad-advanced-elicitation`, `bmad-brainstorming`, `bmad-customize`, `bmad-deep-recon`, `bmad-facilitate`, `bmad-forge-idea`, `bmad-ingest`, `bmad-party-mode`, `bmad-review`, `bmad-shard-pro`, `bmad-toolsmith`, `bmod-core-tools`, `bmod-method`, `bmod-toolsmith`.

**Founder** — `bmad-founder-agent-advisor`.

Note: this install is **ticket-based**, not PRD-and-epics-file-based. There is no `bmad-prd`, `bmad-product-brief`, `bmad-spec`, `bmad-create-epics-and-stories`, `bmad-sprint-planning`, or `bmad-correct-course` skill installed — those were v6 skill IDs. In v7 the equivalent work is done by **`bmad-agent-po` (Sofia)**, who distills input into an initiative, slices it into epics, and slices epics into tickets with requirements. `_bmad/bmm/module-help.csv` still lists the v6 skill IDs and is **stale** — do not follow it.

### Flow (v7 ticket-based)

```
bmad (advisor: what next?)  →  bmad-agent-po (Sofia: initiative → epics → tickets)
   →  bmad-architecture (spine: invariants & boundaries)
   →  bmad-ux (DESIGN.md + EXPERIENCE.md)
   →  bmad-build (Amelia: implement a ticket)
   →  bmad-code-review  →  bmad-qa-generate-e2e-tests  →  bmad-retrospective
```

**Initiatives and tickets** live under the configured output folder. `core.output_folder` resolves to `{project-root}/_bmad-output`. Work for one body of work lives in `initiative-<slug>/` under it; `active_initiative` under `[core]` in `_bmad/custom/config.user.toml` names the one in use — **currently none is set**.

To check or set the active initiative:

```bash
uv run --no-cache "_bmad/scripts/resolve_config.py" \
  --project-root "{project-root}" --key core.output_folder --key core.active_initiative
```

Sofia's ticket store is driven by `uv run {skill-root}/scripts/tickets.py --project-root {project-root}` — commands: `find`, `status`, `next`.

### Conventions that apply across skills

- A line directing you to another file means **read that file in full** — no offset, no limit, no `head`, no `grep`.
- Record **decisions, not rationale** in artifacts; rationale lives in the memlog (`_bmad/scripts/memlog.py`).
- Architecture output is an **architecture spine** — invariants and boundaries, not a full data-shape dump. Seed-level detail belongs in code.
- `bmad-architecture` defaults to a **Coaching path** (it asks before drafting). Only take the Fast path when the user explicitly wants speed.
- AI suggestions are **proposed for user review**, never applied silently — this mirrors BMAD's own approval gates and matches the product requirement.

**Config precedence:** `_bmad/config.toml` and `_bmad/config.user.toml` are installer-managed and **read-only** (regenerated on install). Durable overrides go in `_bmad/custom/config.toml` (team, committed) or `_bmad/custom/config.user.toml` (personal, gitignored). Project name / user name is `prizze`.

### Health check

```bash
uv run --no-cache ".agents/skills/bmad/scripts/knowledge.py" --content --root ".agents/skills"
uv run --no-cache ".agents/skills/bmad/scripts/setup_check.py"
```

`knowledge.py` returns the full help for every installed module plus its topic files, templates, migrations, and a `problems` array — check `problems` is empty after any install or update.

### Milestones

1. Inspect project, environment, BMAD installation ✅
2. Create `CLAUDE.md` ✅
3. Requirements + architecture via BMAD (Sofia initiative → tickets; architecture spine) ✅
4. Design system, splash screen, home interface ✅ — toolchain upgraded to Flutter 3.50.1 / Dart 3.14.0 (AD-1), package renamed to `app.mindspace`, Mindspace launcher icon, native splash with the creator credit in light and dark, design system with a WCAG-validated token set, home screen and About section. Verified on `R58T34N6ARH`.
5. Notes + SQLite persistence — ✅ the domain layer, the drift schema (v3), the write ports, the create-note use case, the three note screens, the routes, the category and tag management surfaces and the category filter are built and verified on the phone. The category picker, the tag chips, the categories screen and the note list's category filter were added on 2026-12-02 and walked on `R58T34N6ARH`.
6. Offline-first synchronization — **in progress** ✅ the outbox drain, the atomic claim, the process-wide single-flight mutex, the conflict resolver, the WorkManager periodic worker, the connectivity and app-resume triggers, and the real sync status on the home screen are built and verified on the phone. Still open: the cloud mirror is unreachable until the Supabase/auth epic lands, so the drain runs and its writes stay queued — the queue is durable and the status is honest, but nothing has yet reached a server.
7. Supabase + authentication — **in progress** ✅ the auth domain, the secure-storage session layer, the `SupabaseClient` construction with the mandatory AD-19 `LocalStorage` override, the app-level auth cubit, the auth gate, the sign-in and account screens, the remote `notes` table with its four RLS policies, the restore path, and the `server/` proxy host with its shared error envelope and its AI and speech stub routes are all built and tested. **Not verified on the phone: sign-up, sign-in, session persistence, the RLS refusal, the restore and the deployed proxy's reachability** — no Supabase project exists, so those need a project URL and anon key via `--dart-define`. Everything else is verified on `R58T34N6ARH`.
8. AI features (summarize, task extraction, tagging, semantic search)
9. Voice capture + security
10. Test, debug, optimize on the physical phone

Keep a working Android build throughout. Each milestone ends with a verified build on the phone, not just a compiling binary.

## Repository layout

```
flutter101/
├── CLAUDE.md              # this file — read it before any work
├── lib/                   # Flutter app source
│   ├── app/               # entry, router, DI composition root (get_it)
│   ├── core/              # config, error taxonomy, logging facade
│   ├── design_system/     # tokens, theme, shared widgets
│   └── features/          # notes · home · about · sync — domain · data · presentation
├── test/                  # flutter_test — unit/ · design_system/
├── integration_test/      # device flows, run against the physical phone
├── android/               # native Android host — splash theme, manifest, gradle
├── _bmad/                 # BMAD runtime: scripts, render/, _config/, config.toml
├── .agents/skills/        # 32 installed BMAD skills (the workflow logic)
├── _bmad-output/          # BMAD artifacts
│   └── initiative-mindspace/
│       ├── initiative-mindspace.md   # R1–R18, C1–C12, Done when, Boundaries
│       ├── product-brief.md          # the source brief, cited by requirement id
│       ├── .memlog.md                # append-only decisions behind the Requirements
│       ├── architecture-mindspace/   # the architecture spine (authoritative)
│       │   ├── architecture-mindspace.md   # 30 ADs, status: final
│       │   ├── .memlog.md                 # the spine's own decision log
│       │   └── reviews/                  # the reviewer gate: rubric, adversary, reality-check, reconcile
│       └── tickets/                  # the 7 epics and their breakdowns
└── docs/                  # project knowledge (per BMAD config)
```

`.aider-desk/` is an installer symlink farm for AiderDesk — not part of the app.

## Environment

**Laptop:** HP EliteBook 820 G3 · Intel Core i5-6300U · 8 GB RAM · Windows 10 Pro 64-bit.

This is a constrained machine. Follow these to avoid thrashing:

- **No Android emulator, no Flutter Web, no Chrome, no desktop builds.** The physical phone is the only target.
- **No Docker, no background servers, no parallel agents.** Run one build at a time.
- Prefer `flutter run` with hot reload (`r`) over rebuilds; use `flutter build apk --debug` only to verify installability.
- Gradle heap is set to `-Xmx8G -XX:MaxMetaspaceSize=4G` in `android/gradle.properties` — more than the machine has physical RAM. The architecture spine replaces the whole `org.gradle.jvmargs` line with `-Xmx2G -XX:MaxMetaspaceSize=1G -XX:ReservedCodeCacheSize=512m -XX:+HeapDumpOnOutOfMemoryError` (AD-24); apply it when you upgrade the toolchain. Changing only the heap number leaves the 4 GB metaspace in place.
- Never terminate unrelated Windows processes. Never delete project files or run destructive cleanup.

**Toolchain (verified installed):** Flutter 3.50.1 (stable) · Dart 3.14.0 · `sdk: ^3.14.0` in `pubspec.yaml`. Upgraded from 3.32.8 / 3.8.1 on 2026-11-29 (AD-1).
**Toolchain (required by the architecture spine):** Flutter 3.50.1 · Dart 3.14.0 · `sdk: ^3.14.0` — **installed and matching**. The Android host runs AGP 9.3.1, Gradle 9.5.0, Kotlin 2.4.20 and `JavaVersion.VERSION_17` / `JvmTarget.JVM_17`, matching the Flutter 3.50.1 template's own pins. The highest package floor in the spine's pinned set is `flutter >=3.44.0` / `sdk >=3.12.0` (`flutter_quill`, `record`, `go_router`, `speech_to_text`), with `freezed` needing Dart `>=3.13.0` — the previous 3.32.8 / 3.8.1 could not resolve it at all. Any later change to `sdk:` moves the same six files in one change: `pubspec.yaml`, this file's toolchain line, `.metadata`, `android/settings.gradle.kts`, `android/gradle/wrapper/gradle-wrapper.properties`, and the Java target in `android/app/build.gradle.kts`.

## Physical Android device — primary debugging target

The connected phone is the only development and testing target.

```
Device ID (adb / flutter): R58T34N6ARH
Model:                    Samsung SM-A135F
Android:                  14 (API 34)
Arch:                     android-arm
```

```bash
adb devices -l                                  # verify USB debugging authorized
flutter devices                                # confirm Flutter sees the phone
flutter run -d R58T34N6ARH                     # build, install, launch, attach
flutter run -d R58T34N6ARH --release           # perf/release verification
adb logcat -s flutter:* AndroidRuntime:E     # app-side logs
adb logcat | grep -i flutter101                # app-scoped logcat
adb shell dumpsys package app.mindspace        # inspect installed app
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

Git Bash rewrites absolute Android paths (`/sdcard/...` becomes a Windows path), so `adb shell uiautomator dump /sdcard/x.xml` silently writes to the wrong place. Export `MSYS_NO_PATHCONV=1` before any adb command that takes an absolute device path.

Inspecting the running app's UI hierarchy — the image-free way to verify a screen:

```bash
export MSYS_NO_PATHCONV=1
adb shell uiautomator dump /sdcard/ui.xml
adb pull /sdcard/ui.xml ./ui.xml
# then parse text / content-desc / bounds out of the XML
```

See § "Image-free and resource-efficient Android debugging" for the full rule set.

`launch_check.png` in the repo root is a prior screenshot of the app running on the device — useful as a visual baseline.

When the phone disconnects, diagnose the connection (USB mode must be File Transfer/MTP, USB debugging enabled, RSA key accepted) — do **not** switch targets to an emulator or web.

Ask the user for intervention only when physical authorization or on-device interaction is genuinely required (e.g. accepting the RSA prompt, granting microphone permission).

## Architecture

**The architecture spine is authoritative.** It lives at `_bmad-output/initiative-mindspace/architecture-mindspace/architecture-mindspace.md` and its 30 ADs are binding decisions, not suggestions. It is `status: final` — it passed a four-lens reviewer gate (rubric, adversary, reality-check, ticket reconcile) whose findings are all applied, and the reviews are kept in `architecture-mindspace/reviews/`. Read it before implementing any feature — it answers the questions this section used to leave open, and where the two disagree, the spine wins.

Shape (from the spine):

```
lib/
├── app/            # app entry, router, DI composition root (get_it), theme wiring
├── core/           # result types, named errors (the AD-18 taxonomy), logging facade, config
├── design_system/  # MindspaceTokens ThemeExtension, typography, spacing, theme data, widgets
├── features/
│   ├── notes/      # domain · data · presentation — owns Note, Category, Tag, the local schema
│   ├── ai/         # domain · data (proxy client) · presentation — owns Task, Proposal
│   ├── voice/      # domain · data · presentation
│   ├── auth/       # domain · data · presentation
│   ├── sync/       # domain · data (outbox drain, conflict resolver) — owns OutboxEntry
│   ├── home/       # presentation
│   └── about/      # presentation
├── data/           # shared local db (drift), secure storage, connectivity
└── l10n/           # ARB files and generated AppLocalizations
server/             # the server-side AI and speech proxy — a separate deployable
```

Layer rules:
- **domain** is pure Dart — `lib/features/*/domain/` imports only `package:mindspace/core/` and Dart SDK libraries. Never `package:flutter`, `package:drift`, `package:sqflite`, `package:supabase_flutter`.
- **data** implements domain repository interfaces; DTOs map to entities at the repository boundary.
- **presentation** talks to use cases / repositories, never to a database or Supabase directly.
- **AI and speech calls go through one server-side proxy** — no provider SDK or key in the app. The proxy host is owned by the cloud epic; each provider adapter inside it is owned by the epic that uses it.

### Notes epic — what is built (2026-11-29)

The notes epic is **partly built**. This records the decisions it settled, because they bind later work.

- **The notes epic owns the shared note types.** `Note`, `Category` and `Tag` live in `lib/features/notes/domain/note.dart`. `NoteSummary`, `HomeCounts`, `NoteQuery` and `NoteSort` live in `lib/features/notes/domain/note_repository.dart`. The home feature **re-exports** `NoteSummary` and `HomeCounts` from there rather than declaring its own copies — a feature never declares a second copy of a shared entity (spine Consistency Conventions). `lib/features/notes/data/notes_store.dart` must not import `lib/features/home/`; the dependency runs notes → home only through the re-export.
- **Domain and drift both declare `Category` and `Tag`.** The drift tables are `Categories` and `Tags` (row classes `Category` and `Tag`); the domain entities have the same names. `notes_store.dart` imports the domain as `domain` and the drift tables unprefixed, so the two never collide. Keep that convention.
- **The body is plain text; search is LIKE.** The rich-text format and full-text search mechanism were open questions on the notes epic. Both were settled on **2026-11-29** as *plain text body + `LIKE` search*, deliberately reversible: FTS5 and rich-text are a separate append-only migration when the AI epic needs them. Do not add FTS5 or a rich-text dependency without asking.
- **Schema version is 2.** `conflicts` and `note_sync_state` were added as the v1 → v2 append-only migration (AD-5, AD-9). Migrations are append-only — never edit a merged one, always add a step.
- **One transaction, one write, one outbox entry.** `NotesStore` performs the entity write and the outbox enqueue inside a single `_database.transaction`. A delete removes the note row and its tag rows and enqueues a `delete` tombstone carrying the note id and the delete timestamp (AD-4). There is no path that writes without enqueueing.
- **The write ports are `NoteStore` (read), `NoteRepository` (read) and `NoteWriter` (write)**, all implemented by `NotesStore` and registered in `lib/app/composition_root.dart`. Later epics depend on these ports, never on `AppDatabase` directly (AD-28).
- **`CreateNote` is the ordinary create-note use case** (AD-12) in `lib/features/notes/domain/create_note.dart`. A typed note, a voice transcript and an approved AI proposal all go through it, so every note write produces exactly one outbox entry. `UuidV7.mint()` mints the device-side id (AD-11); a caller may supply an id to keep it.
- **Screens and routes.** `notes_list_screen.dart`, `note_detail_screen.dart` and `note_editor_screen.dart` are the three note surfaces. Routes are declared once in `lib/app/router.dart` (`notesList`, `noteDetail`, `noteCreate`, `noteEdit`) and reached by name — never by a hand-built path (AD-6). The home screen's tiles (All Notes, Saved, Recently Captured, Categories) and the Quick capture action now reach real routes.
- **Voice capture and AI assistant are inert on the home screen** until their epics ship (AD-22). They render in the muted token colour with a null `onTap` rather than as a dead tap.
- **A screen re-reads the store after a pushed route closes.** The home screen, the note list and the note detail are mounted once, so a note saved or deleted in the editor would not otherwise appear. Each awaits its `pushNamed` call and then calls its cubit's `load()`. Do **not** use `ModalRoute.of(context)!.completed` for this — that future completes when the *screen's own* route is popped, so it never fires while the screen is still up. Await the `pushNamed` future instead.

### Category and tag surfaces — what is built (2026-12-02)

The notes epic's last gap is closed. **A category can now be created, renamed and deleted by the app**, the editor has a category picker and tag chips, and the notes list has a category filter. All of it is verified on `R58T34N6ARH`.

- **A category is one folder; a tag is a label a note can carry many of.** `CategoryWriter` (`lib/features/notes/domain/category_writer.dart`) is the new port, implemented by `NotesStore` and registered in the composition root. It has `createCategory`, `renameCategory`, `deleteCategory` and `createTag`.
- **A category's id is a device-generated UUIDv7**, like every other id in the app (AD-11) — never a slug. **A tag's id is a UUIDv7 too**: the old slug (`label.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-')`) collided on case and collapsed *every* non-Latin label to the same empty id, so '工作' and 'work' were one row and the second was silently dropped. The slug helper is deleted.
- **Categories are device-local.** The outbox is note-keyed — `outbox_entries.noteId` is NOT NULL, `operation` is 'upsert'|'delete', and the drain always writes `/rest/v1/notes`. A note's `categoryId` **does** reach the cloud (it rides on the note write); a category row's own existence, rename and deletion do **not**. Building category-row sync needs an outbox migration, a remote categories table, a drain branch and a new port — a separate piece of work, not a detail.
- **Deleting a category that notes still use is refused**, and the person is told how many notes use it. The schema declares **no foreign keys**, so deleting it would leave those notes pointing at a dead id and their label would resolve to null.
- **Schema version is 3.** The v2 → v3 append-only migration (AD-5) makes the category and tag labels unique. It **de-duplicates first and creates the indexes second**, so it can never fail on an existing install: a duplicate category's notes are repointed at the surviving row (joined on the *label* via the old row, because `notes.category_id` holds an id), and a duplicate tag's join rows are re-inserted with `INSERT OR IGNORE` before the originals are dropped — the composite primary key `(note_id, tag_id)` forbids the same row twice. **The unique indexes must also be created in `onCreate`** — a raw-SQL index is not part of drift's schema, so `createAll()` does not create it.
- **The labels are unique, so a duplicate is a typed refusal**, not a second row: `StorageException(operation: 'duplicate_label')`.
- **The editor's picker is a bottom sheet** (`category_picker_sheet.dart`) that mirrors the app's only other sheet, the sort sheet. It is shared with the notes list so the two cannot drift. **"No category" returns a sentinel**, not null — null is what a *dismissed* sheet returns, and the two mean different things.
- **The editor's tags are chips** (`tag_chips_field.dart`), and a new tag is created *deliberately* through `CategoryWriter.createTag` rather than by the old implicit slug path. `NoteEditorCubit.save()` already accepted `categoryId` and `clearCategory`, so the cubit needed no change for the picker — only the screen did.
- **`NoteQuery.tagIds` now works.** It was documented as working and **silently ignored**; it uses an EXISTS subquery against `note_tags`, and "all of these tags" means all. **`tags()` returns only the tags a note carries**, and orphans are pruned at the end of `_writeTags`.
- **`NoteSummary` carries `categoryId`** as well as `categoryLabel`, so the category pill on the note detail can open the list filtered by that category.
- **The home screen's "Categories" tile was a duplicate of "All Notes"** — it pushed the list with no filter. It now pushes the new `categories` route (`/categories`).
- **Two widget-test traps.** A `TextEditingController` disposed while the `TextField` is still listening to it throws — the dialog must own its controller and dispose it in its own `State.dispose` (`ModalRoute.popped` fires when the route is *popped*, not when its exit animation ends). And the note editor pops itself with go_router's `context.pop`, so a test that saves needs a real `GoRouter` with a route *underneath* it, and the route needs a **`name`** because `pushNamed` takes a name, not a path.

### Sync epic — what is built (2026-11-29)

The sync epic is **built but cannot yet reach the cloud**: the Supabase/auth epic has not shipped, so every remote write fails and stays queued. What *is* verified on the phone is everything that does not need a server — the queue is durable, the claim is atomic, the drain terminates, the status is honest, and the background worker runs.

- **The notes epic exposes the write ports the drain needs** (AD-28): `OutboxStore`, `ConflictStore` and `RemoteNoteApplier`, all declared in `lib/features/notes/data/sync_ports.dart` and implemented by `NotesStore`. `lib/features/sync/` holds **no drift database and no table definition** — it reaches notes-owned tables only through those ports.
- **`OutboxEntry`, `NoteConflict` and `RemoteNote` live in `lib/features/sync/domain/outbox_entry.dart`.** The spine's Consistency Conventions put `OutboxEntry` in the sync epic but shaped by the notes epic, because the outbox *table* is notes-owned. `notes_store.dart` imports that file as `sync_domain` and the drift rows unprefixed — the drift row classes are also called `OutboxEntry` and `Conflict`, so the prefix is what keeps them apart.
- **The drain pulls before it pushes.** This is not a preference: AD-27 says a *pending* tombstone outranks a remote row, and the tombstone is only pending while it has not been drained. Pulling first is what makes that check meaningful. A remote row arriving for an id whose tombstone *has* drained is a conflict with the tombstone as survivor (`resolution_kind` = `delete_vs_update`) — never a silent re-creation.
- **A failed entry must not be re-claimed by the same drain run.** The drain tracks the entries it has attempted and passes them to `claimNext` as `excludeIds`. Without that, a failing network makes the drain spin forever: claim → push fails → release → claim again. The entry stays claimable for the *next* drain, which is what AD-10 asks for.
- **The single-flight mutex is process-wide, not per-instance.** `OutboxDrain._processDrain` is a `static` field, so two drain instances in one process cannot claim the same entry (AD-26). A per-instance field was not enough — the integration test's drain raced the app's own drain until this was fixed.
- **The drain has a time budget** (two minutes) and the HTTP client a fifteen-second timeout. A drain that waits on a dead network must not hold the mutex for minutes; the entries it did not reach stay queued.
- **A pull failure is not a failed entry.** The pull is wrapped so a network error leaves the queue untouched and the drain still returns an outcome, rather than throwing out of `drain()`.
- **The app must not await the sync startup before `runApp()`.** `Workmanager().initialize()` and `registerPeriodicTask()` are platform calls that take seconds; awaiting them in `main()` leaves the native splash on screen while the app is already running. `main()` now calls `runApp()` first and then starts the sync machinery through `unawaited(_startSync())`.
- **The three triggers** (AD-10) are `SyncCoordinator.start()` for connectivity, `SyncLifecycleListener` for app resume, and the WorkManager periodic worker. All three verified on `R58T34N6ARH`: connectivity fired at launch, the worker ran and reported `Worker result SUCCESS`, and resume fired on background→foreground.
- **The `dataSync` foreground-service type stays off.** The merged manifest on the device carries `INTERNET`, `ACCESS_NETWORK_STATE`, `POST_NOTIFICATIONS`, `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_SHORT_SERVICE`, `WAKE_LOCK` and `RECEIVE_BOOT_COMPLETED` — and **no** `FOREGROUND_SERVICE_DATA_SYNC` (AD-10, AD-19).
- **The home screen's Synchronisation status reads the real queue.** `OutboxStateReader` reads `pendingCount` / `claimedCount` / `failedCount` from the outbox and the connectivity signal, so it reports *up to date*, *pending changes*, *offline*, *syncing* or *sync failed* from the actual state. The tile also surfaces the unresolved conflict count, and the note detail shows the retained version for review (AD-9).
- **The cloud epic replaces `NoSessionTokenReader`.** Until it does, every remote call raises `AuthRequiredException` and the drain leaves its entries queued. This is honest, not a stub pretending to work (AD-22).

### Cloud account epic — what is built (2026-11-30)

The cloud account epic is **built but cannot reach a server**: no Supabase project exists, so there is no URL and no anon key. What is verified is everything that does not need one — the auth surface, the session storage, the remote schema, the RLS policies, the restore path and the proxy host. **Sign-up, sign-in, session persistence, the RLS refusal, the restore and the deployed proxy's reachability are NOT verified**, and they are not claimed anywhere.

- **The `LocalStorage` override is mandatory, not optional** (AD-19). `supabase_flutter` 2.18.3 installs `SharedPreferencesLocalStorage` when none is supplied — the access and refresh tokens would land in plain preferences. `SecureStorageLocalStorage` (`lib/features/auth/data/secure_storage_local_storage.dart`) implements the provider's five-method `LocalStorage` over `flutter_secure_storage`, under one namespaced key `mindspace.supabase.session` — deliberately **not** the package's default `sb-<host>-auth-token`, so an accidental default cannot write a second copy. The provider's **PKCE** store defaults to plain preferences too, so `SecureStoragePkceStorage` is supplied as well.
- **`publishableKey`, not `anonKey`.** `anonKey` is `@Deprecated`, and a deprecated use is an analyzer info — which `--fatal-infos` turns into a failure. `AppConfig.supabaseAnonKey` keeps its name (AD-15's typed-getter surface) and is passed as `publishableKey`.
- **Two provider name collisions bite immediately.** `supabase_flutter` transitively exports `storage_client`'s `StorageException` and its own `AuthUser` and `Session`. The app's canonical AD-18 types win: `import 'package:supabase_flutter/supabase_flutter.dart' hide StorageException;` and `as provider` for the rest.
- **The session token is read from disk, never from memory.** `SecureSessionTokenReader` reads the persisted session blob directly, so it works in the WorkManager background isolate where no Supabase client and no cubit exist (AD-10). The blob's format is the provider's own (`jsonEncode(session.toJson())`) — `access_token`, `expires_at` in Unix **seconds**, `refresh_token`, `user`.
- **The background drain renews an expired session.** The persisted access token expires, so the reader performs a refresh-token grant against `POST {SUPABASE_URL}/auth/v1/token?grant_type=refresh_token` with the anon key, writes the new blob back, and returns the fresh token. `package:http` only. A failed refresh leaves the entry queued (AD-10's retry semantics) rather than failing the drain.
- **The gate, not a router redirect.** `AuthGate` sits above `MaterialApp.router`; while there is no session the router is never mounted, so a deep link cannot reach a protected screen. The router needs no `redirect` and no `refreshListenable`, and its paths stay declared once and reached by name (AD-6). **The app stays usable without a cloud** — the notes live on the device and local reads never wait on the network (AD-3) — so `AuthUnavailable` shows the app, not a dead end.
- **`Supabase.initialize` is fired after `runApp()`,** through `unawaited(_startCloud())`. It reads the Keystore through a platform channel, and awaiting a platform call before the first frame hangs the native splash (the same bug the sync epic hit).
- **The remote table is snake_case** — `category_id`, `tags`, `was_captured_by_voice`, `updated_at` — with a `_toRemoteRow` mapper in the gateway that drops `updatedAt` (the server stamps it, AD-9). The table and its four RLS policies live in `server/supabase/migrations/20261130000000_cloud_account_notes.sql`.
- **The restore triggers the existing drain; it does not add a second import path.** `SyncCoordinator.drainNow()` runs the drain, whose pull is the only code permitted to write a remote row into the local store, and it imports each row under its original device-generated id (AD-11, AD-28). `RemoteNoteGateway.remoteNoteIds()` — implemented but previously called by nothing — became the account screen's *"N notes in your cloud account"*.
- **The `server/` proxy is one deployable on the Supabase edge runtime** (AD-24): one route table, one error envelope `{ "error": { "code", "message", "retryable" } }`, one logging policy. Every route verifies the caller's Supabase JWT before dispatch. The AI and speech stubs return **HTTP 501** with `code: "NOT_IMPLEMENTED"` — never 200. The logger reads only the route, the method, the status and the duration; it never touches a request or response body, for JSON routes and multipart audio alike.
- **A secret name cannot start with `SUPABASE_`** — the platform reserves that prefix. The adapter epics' provider keys are named `AI_PROVIDER_API_KEY` and `SPEECH_PROVIDER_API_KEY`.
- **Four latent bugs in existing code were found and fixed.** The gateway wrote camelCase and read snake_case; a 401 was not mapped to `SessionExpiredException` (and the fix was itself swallowed by the gateway's `on Exception` catch, which rethrew only `NetworkException` and `ApiException`); the pull resurrected tombstoned notes; and the parser expected `[{label: …}]` while the column holds `['…']`, silently dropping every tag on every pull.
- **Two testing traps worth remembering.** Never `cubit.close()` a cubit a `BlocProvider.value` still holds — the provider keeps its subscription to a stream that never completes and the test hangs for the full timeout. And a `MaterialApp` created inside a `BlocBuilder`'s builder gives the app a fresh navigator on every state change, which restarts its animations and never lets the tree settle.


State management: **BLoC/Cubit** for the whole app (AD-6). Do not mix paradigms. `freezed` + `build_runner` are the only generators; generated output is committed, never hand-edited.

Offline-first mechanics (fixed by the spine):
- SQLite is the **read source of truth**; every read resolves locally and never waits on network. Local store is **drift** — `sqflite` is not a direct dependency.
- A local mutation writes the entity **and** enqueues its outbox entry in one transaction (AD-4). Deletes enqueue a tombstone.
- The **notes epic owns the entire local schema**, including the outbox and semantic index tables. No other epic adds a table (AD-5). Other epics reach its tables only through the notes epic's `NoteStore` / `OutboxStore` / `ConflictStore` ports — `features/sync/data/` holds no drift database and no table definition (AD-28).
- The drain is a **WorkManager job** (AD-10), idempotent and resumable, keyed on the outbox entry id. Claiming an entry is one atomic conditional update, and at most one drain runs at a time — the connectivity trigger, the app-resume trigger and the periodic worker share a mutex or a WorkManager unique-work name (AD-26).
- A local tombstone **outranks any remote row** for the same note id; a remote row arriving after the tombstone has drained is recorded as a conflict, never a silent re-creation (AD-27).
- Conflicts keep **both versions** (AD-9): the survivor is written to the note, the other is retained in a notes-owned `conflicts` table and shown to the user. The remote `updated_at` is server-stamped and the last-seen value is recorded in a notes-owned `note_sync_state` table, so detection compares two server clocks, not the device's.
- Note ids are device-generated **UUIDv7**, identical on device and in the cloud (AD-11). The proxy never mints, assigns or echoes a domain entity id (AD-30).
- An AI result is a **proposal**, not an entity: it carries no persisted id and no outbox entry. Approval calls the ordinary note use case and produces exactly one note write keyed on the note id, and is idempotent (AD-8, AD-29). A proxy response the user will see is written locally before it is displayed (AD-3).

Toolchain note: the spine pins **Flutter 3.50.1 / Dart 3.14.0** (AD-1). The installed 3.32.8 / 3.8.1 is below the floor of every pinned package, so the upgrade is the foundation epic's first action, and it moves `pubspec.yaml`, `CLAUDE.md` § Environment, `.metadata`, `android/settings.gradle.kts`, `android/gradle/wrapper/gradle-wrapper.properties` and the Java target in `android/app/build.gradle.kts` together.

### Android specifics

- Package / applicationId: **`app.mindspace`** — renamed from `com.example.flutter101` on 2026-11-29 (AD-1, foundation epic). `MainActivity.kt` and the namespace in `android/app/build.gradle.kts` moved together.
- Native splash: `android/app/src/main/res/values/styles.xml` (`LaunchTheme` + `NormalTheme`) with `drawable/launch_background.xml` and `drawable-v21/launch_background.xml`, plus `values-night/styles.xml` for dark mode. All four files exist in the stock scaffold, but the night theme resolves to the *same* flat-white `@drawable/launch_background` — so the dark variant and its own drawable are foundation-epic deliverables, not existing state. The "Designed & Built by Prize" signature must be rendered by the native launch theme — this is the artifact that shows during real startup, before Flutter's first frame.
- `AndroidManifest.xml` declares the launcher activity and `INTERNET` (the sync drain needs it, AD-10). Add `RECORD_AUDIO` (voice) and camera only as features require them; keep `android:exported="false"` on everything not a launcher entry. Note that plugin manifests merge in their own permissions — `workmanager_android` contributes `POST_NOTIFICATIONS`, `FOREGROUND_SERVICE` and `FOREGROUND_SERVICE_SHORT_SERVICE`, and WorkManager adds `WAKE_LOCK` and `RECEIVE_BOOT_COMPLETED` — so audit the *merged* manifest, not the app's (AD-19). The merged manifest on the device was audited on 2026-11-29 and carries no `FOREGROUND_SERVICE_DATA_SYNC`, which is what AD-10 requires. `android:allowBackup="false"` is set, without which `flutter_secure_storage` throws `InvalidKeyException: Failed to unwrap key`.
- Release builds currently sign with the debug key (`signingConfig = signingConfigs.getByName("debug")`) — must be replaced with a real signing config before any distribution.

## Coding standards

Dart/Flutter conventions (see `~/.claude/rules/ecc/dart/` for the full set):

- `dart format` everything; 80-col default; trailing commas on multi-line arg lists.
- **Immutability is critical** — build new objects, never mutate in place. `copyWith()` on state classes; `const` constructors wherever fields are `final`.
- Prefer `final` over `var`; avoid `!` and `late`; use Dart 3 pattern matching and sealed classes for closed state hierarchies with exhaustive `switch`.
- File names `snake_case`, classes `PascalCase`, members `camelCase`, top-level constants `SCREAMING_SNAKE_CASE`.
- Named exception types in `on` clauses — never bare `catch (e)`, never catch `Error` subtypes.
- `await` every future or wrap in `unawaited()`; check `context.mounted` after any `await` that precedes a `BuildContext` use.
- `package:` imports only, ordered `dart:` → external → internal. No unused imports.
- Never edit generated files (`.g.dart`, `.freezed.dart`, `.gr.dart`); keep generator annotations on the canonical source only. Commit generated files if code generation is introduced.
- Use `package:` imports for the app itself once the package is renamed (e.g. `package:mindspace/...`).

### Testing

- `flutter_test` is wired up. The default counter smoke test in `test/widget_test.dart` is **gone** — replaced by the real suites below.
- Layout: `test/unit/`, `test/widget/`, `test/architecture/`, `test/golden/`, `integration_test/` for device flows, and `server/` for the proxy's Deno suites.
  - `test/unit/notes/` — `notes_store_test.dart` (writes, outbox pairing, filters, durability against a file-backed SQLite), `notes_cubit_test.dart` (state transitions), `uuid_v7_test.dart`, `categories_test.dart` (the category write path), `tags_test.dart` (tag identity, orphans, the tag filter), `migration_test.dart` (the v2 → v3 upgrade against a real version-2 install).
  - `test/unit/sync/` — `outbox_drain_test.dart` (push, resume, single-flight, pull, tombstone precedence, both-versions conflict resolution), `sync_state_port_test.dart` (the real queue state and the conflict count), `remote_note_gateway_test.dart` (the error taxonomy, the remote column names, the tombstone filter), `restore_test.dart` (a remote note imported under its original id).
  - `test/unit/auth/` — `auth_cubit_test.dart` (the state machine and every error mapping), `secure_storage_local_storage_test.dart` (the five `LocalStorage` methods), `auth_session_store_test.dart` (the persisted blob), `session_token_reader_test.dart` (the token is read with no client and no cubit — the isolate-safety property), `session_refresh_test.dart` (the refresh-token grant), `supabase_client_options_test.dart` (the `LocalStorage` is the secure one, not `SharedPreferencesLocalStorage`).
  - `test/widget/notes/notes_list_screen_test.dart` — the note list's empty, populated and no-match states.
  - `test/widget/notes/note_detail_screen_test.dart` — the conflict-review surface: the retained version is user-visible and the deletion case reads correctly (AD-9).
  - `test/widget/home/home_screen_test.dart` — the Synchronisation tile's real state and the conflict badge.
  - `test/widget/notes/note_editor_screen_test.dart` — the category picker and the tag chips.
  - `test/widget/notes/categories_screen_test.dart` — the categories screen, their note counts, and the refused delete.
  - `test/widget/auth/` — `auth_gate_test.dart` (the gate swaps the tree), `sign_in_screen_test.dart`, `account_screen_test.dart`.
  - `test/unit/home/home_cubit_test.dart` — home state transitions.
  - `test/architecture/` — `config_isolation_test.dart` (only `core/config.dart` reads the environment), `no_secrets_in_app_test.dart` (no key-shaped literal; only the logging facade prints), `route_paths_declared_once_test.dart` (route paths live in the router; screens reach routes by name).
  - `test/design_system/theme_contrast_test.dart` — WCAG 2.2 AA contrast and theme shape (AD-23, AD-13).
  - `integration_test/notes_flow_test.dart` — the note flow against the **real** device store on `R58T34N6ARH`.
  - `integration_test/sync_flow_test.dart` — the queue's durability on the device, the real sync status, and a drain against an unreachable cloud leaving its entry queued.
  - `integration_test/secure_storage_test.dart` — the session is written to secure storage and read back through the platform's own channel, on the real device.
  - `server/functions/mindspace-proxy/*_test.ts` and `server/tests/migration_policies_test.ts` — the Deno suites: the envelope's shape, the route table, the stubs' 501, **the multipart marker never reaching the log**, and the migration's four RLS policies. They need no project, no Docker and no background server.
- Hand-written fakes over mocks for complex dependencies; `mocktail` for simple mocks.
- Target 80%+ line coverage on business logic (domain + state management).
- Test every state transition: loading → success, loading → error, retry.
- When a test needs drift's `isNull`/`isNotNull`, import `package:drift/drift.dart` with `hide isNotNull, isNull` — they collide with `package:matcher`.
- In a widget test, import `package:material_ui/material_ui.dart` (not `package:flutter/material.dart`) for `MaterialApp` and `TextField` — both packages export them and the import collides.
- **A test that hangs is a bug, not a slow test.** The drain's first implementation looped forever on a failing gateway — claim → fail → release → claim again. Run a test that touches the drain with a `timeout` so the hang surfaces as a failure rather than a wedged runner, and check `Get-Process dart` for orphans afterwards.
- **Running the integration test replaces the installed app.** `flutter test integration_test/... -d R58T34N6ARH` installs a test harness over the app and leaves it uninstalled or replaced afterwards. Reinstall with `adb install -r build/app/outputs/flutter-apk/app-debug.apk` before driving the app by hand again.

## Commands

```bash
# Analyze
dart analyze                                  # full static analysis
dart analyze --fatal-infos                    # CI-strict
dart format .                                 # format all
dart format --set-exit-if-changed .           # CI check

# Test
flutter test                                  # all tests
flutter test test/unit/foo_test.dart          # single file
flutter test --plain-name "returns empty list"  # single test by name
flutter test --coverage                       # with coverage (lcov.info)
flutter test --update-goldens                 # accept intentional golden changes

# Build / run
flutter run -d R58T34N6ARH                    # debug on physical phone
flutter run -d R58T34N6ARH --release          # release on phone
flutter build apk --debug                     # debug APK
flutter build apk --release --obfuscate --split-debug-info=./debug-info/
flutter build appbundle --release             # Play Store bundle

# Device
adb devices -l
adb logcat -s flutter:* AndroidRuntime:E
adb install -r build/app/outputs/flutter-apk/app-release.apk

# Dependencies
flutter pub get
flutter pub outdated
flutter pub upgrade
dart run build_runner build --delete-conflicting-outputs   # if codegen introduced

# The server-side proxy (Deno). No project, no Docker, no background server.
cd server/functions/mindspace-proxy && deno test --allow-env --allow-net --allow-read
cd server/tests && deno test --allow-env --allow-net --allow-read
deno fmt --check                     # the server's formatting gate

# The cloud features need a project URL and an anon key (public identifiers,
# not secrets) — they arrive through --dart-define and nowhere else (AD-15).
flutter run -d R58T34N6ARH \
  --dart-define=SUPABASE_URL=https://<ref>.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=<the anon or publishable key>

# BMAD
npx bmad-method install       # reinstall/refresh the _bmad runtime
npx skills add bmad-code-org/BMAD-METHOD --skill <name>   # add a missing skill

# Render a skill before following it (REQUIRED — never read raw SKILL.md)
uv run --no-cache "_bmad/scripts/render_skill.py" \
  --project-root "$PWD" --skill "$PWD/.agents/skills/<skill-name>"

# BMAD config + health
uv run --no-cache "_bmad/scripts/resolve_config.py" \
  --project-root "$PWD" --key core.output_folder --key core.active_initiative
uv run --no-cache ".agents/skills/bmad/scripts/knowledge.py" --content --root ".agents/skills"
uv run --no-cache ".agents/skills/bmad/scripts/setup_check.py"

# Ticket store (Sofia)
uv run --no-cache ".agents/skills/bmad-agent-po/scripts/tickets.py" --project-root "$PWD" status
```

### Code generation

Not currently used. If `freezed`, `json_serializable`, `drift`, or `riverpod_generator` are introduced, add the generators to `dev_dependencies`, commit the generated files (or gitignore them consistently — pick one), and regenerate with `dart run build_runner build --delete-conflicting-outputs` rather than hand-editing.

## Git

This directory is **not currently a git repository**. When it is initialized:

- Conventional commits: `feat:`, `fix:`, `refactor:`, `docs:`, `test:`, `chore:`, `perf:`, `ci:`.
- Commit per logical unit, not one giant commit.
- Never commit `.env`, keystore files, signing keys, `debug-info/`, or device logs.

## Image-free and resource-efficient Android debugging

Our NIM API provider rejects requests containing more than 8 images, causing HTTP 400 errors. This also prevents conversation compaction and interrupts development.

Therefore, establish these mandatory rules:

### 1. No screenshot-based debugging

- Do not capture Android screenshots during development.
- Do not request, attach, upload or send screenshots or other image files to the AI provider.
- Do not use screenshot-based tools or image-reading workflows to inspect the application.
- Do not generate image attachments for routine UI verification.
- Keep development and debugging requests text-only.

### 2. Use alternative physical-device debugging methods

Use:

- `adb logcat` for Android runtime errors and crashes.
- `flutter logs` for Flutter runtime diagnostics.
- `flutter analyze` for static analysis.
- `flutter test` for unit and widget tests.
- Flutter integration tests on the connected physical Android phone.
- `adb shell dumpsys` for Android activity, window and system diagnostics.
- `adb shell uiautomator dump` to obtain the Android UI hierarchy as XML.
- ADB commands to inspect application installation, permissions and process status.
- Flutter and Android build logs to diagnose compilation failures.

### 3. UI verification without images

- Inspect widget structure, text, accessibility labels, semantics and layout properties.
- Use Android UI hierarchy XML to inspect visible elements and their bounds.
- Use automated widget and integration tests to verify navigation, buttons, forms and interactions.
- Verify application startup, functionality and performance on the actual connected phone.
- Diagnose visual-layout issues using widget properties and layout constraints instead of uploading screenshots.

### 4. Error reporting

- Capture relevant error messages as plain text.
- Identify root causes before changing code.
- Avoid unnecessarily repeating expensive build operations.
- Never conceal an error or claim visual verification that has not occurred.

### 5. Strict API protection

- Keep all AI-provider requests free of screenshot and image attachments.
- Avoid unnecessary image context in tool calls.
- Prevent the recurring NIM 400 error caused by excessive image attachments.

This section supplements all existing CLAUDE.md instructions. Do not remove or modify any unrelated project instructions.
