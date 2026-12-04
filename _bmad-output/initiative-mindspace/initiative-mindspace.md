---
tracker_id: ""
id: ""
type: initiative
title: Mindspace
parent: none
covers: []
sources:
  - _bmad-output/initiative-mindspace/product-brief.md
  - CLAUDE.md
companions:
  - _bmad-output/initiative-mindspace/architecture-mindspace/architecture-mindspace.md
after: []
assignee: ""
refined: false
hitl: false
risk: high
---

# Mindspace

## Description

Mindspace is an offline-first personal knowledge management Android application. A person captures thoughts by writing or voice, organises them into notes with categories and tags, retrieves them by keyword or by meaning, and turns them into actionable tasks with AI assistance that they review before accepting. Their notes live on the device first and reach the cloud second, so nothing they wrote is ever stranded by a missing connection.

## Outcome

A person who thinks in fragments can capture a thought in seconds, trust that it is safe without a network, and find it again by meaning rather than by remembering the exact words they used.

## Requirements

- **R1** (brief section 5, Notes management): A user can create, edit and delete notes; rich-text content is preserved across those operations.
- **R2** (brief section 5, Notes management): Every note carries categories, tags, a favourite flag, a pinned flag and an archived flag, each independently settable and removable.
- **R3** (brief section 5, Notes management): A user can search, filter and sort notes by keyword, category, tag, favourite, pinned and archived state.
- **R4** (brief section 5, AI intelligence): The app can summarize a note, extract actionable tasks from it, identify its key information and propose tags, each proposal shown for the user to review and approve or reject.
- **R5** (brief section 5, AI intelligence): The app can find notes by a natural-language question rather than a keyword, returning the notes that match its meaning.
- **R6** (brief section 5, Voice capture): A user can record or dictate a thought, receive a speech-to-text transcript, edit the transcript and only then save it as a note.
- **R7** (brief section 5, Voice capture): The app requests microphone permission explicitly, and states the reason when permission is absent or refused.
- **R8** (brief section 5, Offline-first): A user can create, edit, search and read notes with no network connection, and the app never blocks a read on a network call.
- **R9** (brief section 5, Offline-first): Every local write is queued durably and drained to the cloud when connectivity returns, so a change made offline reaches the cloud later without the user repeating it.
- **R10** (brief section 5, Offline-first): When the same note changed in two places, the app resolves the conflict without losing either version and tells the user which outcome it chose.
- **R11** (brief section 5, Security and cloud): A user signs in with a Supabase-backed account, and can read and write only their own notes, enforced by Row Level Security on the server.
- **R12** (brief section 5, Security and cloud): Notes and sessions survive a reinstall from a cloud backup, and the app restores them on sign-in.
- **R13** (brief section 7, Home screen): The home screen shows the Mindspace name, the tagline "Your mind, organised.", a search field reading "Search your memories...", and entries for All Notes, Saved, Recently Captured, Categories, Recent notes, Quick capture, Voice capture, AI assistant and Synchronization status.
- **R14** (brief section 7, General design standards): The app uses one reusable design system supplying light and dark themes, typography, spacing, iconography, note cards, animations and accessible colour, plus distinct loading, empty and error states.
- **R15** (brief section 7, Special creator signature): The exact text "Designed & Built by Prize" appears on the native Android splash screen during real app startup, positioned near the bottom, legible at any screen size, in a custom typographic treatment with a subtle fade-in, with the Mindspace name remaining the dominant identity.
- **R16** (brief section 7, Special creator signature): The exact text "Designed & Built by Prize" also appears in the app's About section.
- **R17** (brief section 7, General design standards): Every value shown in the app is read from real stored data, not from hardcoded placeholder content.
- **R18** (brief section 8, Execution and quality control): The app runs on the physical phone without a crash or a stalled frame under the everyday flows it supports, and ships as a release build signed with a real key rather than the debug key.

## Constraints

- **C1** (brief section 5, Security and cloud): No private API key or secret is embedded in the Flutter application; genuine secrets live behind a server-side API and compile-time config comes from `--dart-define`.
- **C2** (brief section 5, Security and cloud): Note content, auth tokens and transcript text are never written to logs, including `print`, `debugPrint` and crash reports.
- **C3** (brief section 5, Security and cloud): The app does not claim end-to-end encryption unless it is genuinely implemented end to end.
- **C4** (brief section 5, Security and cloud): Local secrets and session tokens are held in Android Keystore-backed secure storage where the platform supports it.
- **C5** (brief section 6, Technology and architecture): UI, business logic, repositories, local storage, cloud synchronization and AI services are separated, and the AI service layer is modular and server-backed rather than a provider SDK called directly from the device.
- **C6** (brief section 1, Development constraints): The only build and test target is the connected physical Android phone; no emulator, Flutter Web, Chrome or browser preview is used.
- **C7** (brief section 1, Development constraints): The development loop fits an 8 GB, i5-6300U Windows laptop — one build at a time, incremental builds and hot reload preferred, no Docker, no background servers, no parallel agents.
- **C8** (brief section 7, Special creator signature): The creator credit reads exactly "Designed & Built by Prize" — the full name is never used and no company, studio or developer brand is invented.
- **C9** (brief section 7, Special creator signature): The signature is shown by the native Android launch theme during real startup; no artificial delay is added to make it visible.
- **C10** (brief section 8, Execution and quality control): An unfinished feature is never presented as working and never replaced by a fake implementation; a feature counts as working only after it is verified on the physical phone.
- **C11** (brief section 2, BMAD Method): Requirements, architecture, planning, implementation and testing follow the installed BMAD skills rather than invented commands.
- **C12** (brief section 1, Development constraints): Existing project code and functionality are preserved, unrelated Windows processes are never terminated, and project files are never deleted without justification.

## Done when

- A person opens Mindspace on a physical Android phone and sees the Mindspace brand, the tagline, a working search field and a home screen whose every entry leads somewhere real.
- The exact text "Designed & Built by Prize" is on the native splash during real startup and in the About section.
- A note written on the device with no network is searchable and readable, and reaches the cloud when the connection returns without being rewritten.
- An AI summary, extracted task, key-information list and tag proposal all appear as reviewable proposals that the user accepts or rejects.
- A spoken thought becomes an editable transcript the user confirms before it is saved as a note.
- Two devices editing one note produce a resolved outcome that keeps both versions and tells the user which one won.
- The app is verified running on the physical phone, with every claim above checked on that device rather than inferred from a passing build.

## Boundaries

- **Out of scope**: iOS, desktop and web targets — the phone is the only target (C6).
- **Out of scope**: multi-user collaboration, shared notebooks, and note versioning history — the brief describes a single person's private memory.
- **Out of scope**: end-to-end encryption of note content — permitted only if genuinely implemented, and not part of this initiative (C3).
- **Out of scope**: importing from or exporting to third-party note services.
- **Touch point**: Supabase — the hosted Postgres and auth backend; owner: epic-cloud-account.
- **Touch point**: the server-side AI and speech proxy host — routing, auth forwarding, request-logging policy and error shape; owner: epic-cloud-account.
- **Touch point**: the AI provider adapter inside that proxy — owner: epic-ai-intelligence.
- **Touch point**: the speech-to-text provider adapter inside that proxy — owner: epic-voice-capture.
- **Tracer path**: capture a thought by voice or keyboard → store it locally → see it on the home screen → find it by keyword and by meaning → let AI propose a summary, a task and tags → approve some of them → sync it to the cloud.
- **Must not change**: the exact wording "Designed & Built by Prize" and "Your mind, organised." (C8, R13).
- **Must not change**: locally saved notes remain readable with no network (R8).

## References

- product brief — `_bmad-output/initiative-mindspace/product-brief.md`, sections 1–9
- product brief — `_bmad-output/initiative-mindspace/product-brief.md`, section 5, Essential features
- product brief — `_bmad-output/initiative-mindspace/product-brief.md`, section 7, Special creator signature
- architecture — `_bmad-output/initiative-mindspace/architecture-mindspace/architecture-mindspace.md`, AD-1 through AD-25
- architecture — `_bmad-output/initiative-mindspace/architecture-mindspace/architecture-mindspace.md`, Consistency Conventions
- project constraints — `CLAUDE.md`, Environment
- project constraints — `CLAUDE.md`, Physical Android device

## Notes

- Decision: 2026-11-28 — the local database is drift over sqflite, and `sqflite` is not a direct dependency; the app reaches SQLite only through drift (AD-2). This supersedes the earlier assumption that the accessor was sqflite reached through a drift-style typed layer.
- Assumption: the AI provider is reached through a server-side proxy the team controls, not a vendor SDK embedded in the app — the brief requires a secure server-side AI API integration and forbids embedded keys.
- Decision: 2026-11-27 — state management is BLoC/Cubit for the whole app, with no mixing of paradigms. Every epic that touches UI state waits on this one decision.
- Decision: 2026-11-27 — the application id is renamed from `com.example.flutter101` to a Mindspace id before any release build; `MainActivity.kt` and the namespace in `android/app/build.gradle.kts` move together. A `com.example` id contradicts the premium product the brief describes.
- Decision: 2026-11-27 — release builds are signed with a real key before distribution, since the current config signs release with the debug key.
- Decision: 2026-11-27 — the epic cut follows the brief's own nine milestones, merged where two milestones share a deployment boundary. Notes, offline-sync, Supabase+auth, AI, voice and device-hardening each deliver and deploy together; the app-foundation epic opens the build because the scaffold and design system are the platform baseline every later epic stands on.
- Open question: which Supabase project and credentials will back the cloud, and does the team already have one provisioned — the AI, voice and sync epics cannot be finished without it.
- Open question: which speech-to-text service backs voice capture — the brief requires speech-to-text but names no provider, and the answer changes the AI service layer's shape.
- Open question: for a note changed in two places, does the user resolve the conflict or does the app choose — the brief requires no data loss and no silent drop, but not who decides.
- Open question: is the AI assistant a chat surface over the note collection or a set of per-note actions — the brief lists both capabilities and does not say which shape the assistant takes.
- Open question: what is the sync conflict policy for deletions — a note deleted on one device and edited on another is a case the brief does not cover.
- Decision: 2026-11-27 — the brief's nine milestones become the epic breakdown, one epic per milestone cluster, rather than requirements re-derived per epic. The milestones are the user's own ordering and carry their intent better than a fresh split.
