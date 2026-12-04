# Mindspace

**Your mind, organised.**

Mindspace is an offline-first, AI-powered personal knowledge management app
for Android. Notes live on the device in SQLite and are the source of truth
for every read — no screen waits on a network call. Changes queue for sync
and drain when connectivity returns.

---

## Features

| Area | What it does |
|---|---|
| **Notes** | Create, edit, organise, search, filter and sort. Categories, tags, favourites, pinning and archiving. |
| **Offline-first** | SQLite (drift) is the read source of truth. Every write is local and durable; sync is a background drain. |
| **Sync** | An outbox drain with atomic claiming, a process-wide single-flight mutex, tombstone precedence and two-version conflict resolution. |
| **Cloud account** | Supabase auth with Row Level Security, sessions in `flutter_secure_storage`, and an Android Keystore-backed key. |
| **AI (in progress)** | Summarize, extract tasks, identify key info and suggest tags — always as a **proposal** for review, never applied silently. |
| **Voice (planned)** | Record, dictate, edit the transcript before saving, with explicit microphone permission handling. |

---

## Architecture

```
lib/
├── app/            # entry point, router, DI composition root (get_it)
├── core/           # result types, the error taxonomy, the logging facade, config
├── design_system/  # tokens, theme, shared widgets
├── features/
│   ├── notes/      # domain · data · presentation — owns the local schema
│   ├── ai/         # domain · data (proxy client) · presentation
│   ├── voice/      # domain · data · presentation
│   ├── auth/       # domain · data · presentation
│   ├── sync/       # domain · data — owns OutboxEntry
│   ├── home/       # presentation
│   └── about/      # presentation
├── data/           # shared local db (drift), secure storage, connectivity
└── l10n/           # ARB files and generated localisations

server/             # the server-side AI and speech proxy — a separate deployable
```

**Layer rules.** The `domain` layer is pure Dart — it imports only
`package:mindspace/core/` and the Dart SDK. `data` implements domain
repository interfaces. `presentation` talks to use cases and repositories,
never to a database or to Supabase directly. All AI and speech calls go
through **one server-side proxy**; no provider SDK or key ever lives in the
app.

The authoritative architecture decisions live in
`_bmad-output/initiative-mindspace/architecture-mindspace/architecture-mindspace.md`.

---

## Toolchain

- **Flutter 3.50.1** (stable) · **Dart 3.14.0** · `sdk: ^3.14.0`
- **drift** 2.35.4 over SQLite — `sqflite` is not a direct dependency
- **BLoC/Cubit** for all state · **go_router** for routing · **get_it** for DI
- Note and category ids are device-generated **UUIDv7**s
- Material widgets moved out of the SDK in Flutter 3.50, so the app imports
  `package:material_ui/material_ui.dart` — **never**
  `package:flutter/material.dart`

---

## Running it

The app is fully usable without a cloud account. To enable the cloud
features, supply the public identifiers at build time:

```bash
flutter pub get
flutter run -d <device-id> \
  --dart-define=SUPABASE_URL=https://<ref>.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=<the anon or publishable key>
```

The Supabase URL and anon key are **public identifiers** — Row Level
Security is what protects the data. Genuine secrets (the AI and speech
provider keys) live only in the server-side proxy's environment, never in
the app and never in this repository.

### The proxy

```bash
cd server/functions/mindspace-proxy && deno test --allow-env --allow-net --allow-read
cd server/tests && deno test --allow-env --allow-net --allow-read
```

The AI and speech routes currently return **HTTP 501** with
`code: "NOT_IMPLEMENTED"` — they are honest stubs, not working providers.

---

## Testing

```bash
dart analyze --fatal-infos          # strict static analysis
dart format --set-exit-if-changed .
flutter test                         # unit, widget and architecture suites
flutter test integration_test/... -d <device-id>   # device flows
```

Layout: `test/unit/`, `test/widget/`, `test/architecture/`, `test/design_system/`,
`integration_test/` and `server/`. The architecture suite enforces the
layer rules — that only `core/config.dart` reads the environment, that no
key-shaped literal exists in the app, and that route paths live in one
place.

---

## Design principles

- **The local write is the truth.** A note and its outbox entry land in one
  transaction. There is no path that writes without enqueueing, and none
  that enqueues without writing.
- **AI output is proposed, never applied.** Approval calls the ordinary note
  use case, so every note write produces exactly one outbox entry.
- **Honest status.** If the cloud is unreachable, the app says so rather than
  implying a sync that did not happen.
- **Nothing sensitive is logged.** Note bodies, tokens and transcripts never
  reach the log or a crash report.

---

## Status

Milestones 1–5 are complete and verified on a physical Android device:
the design system, the native splash, the home screen, the notes feature
with its SQLite persistence, and the category and tag management surfaces.

Milestones 6 and 7 are built but need a Supabase project to reach a server.
Milestones 8–10 (AI features, voice capture, and release hardening) follow.

---

## Credits

**Designed & Built by Prize**
