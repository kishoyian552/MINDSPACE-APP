# Rubric Walker Review — Architecture Spine: Mindspace

**Lens:** good-spine checklist (reviewer-gate.md, final paragraph)
**Subject:** `_bmad-output/initiative-mindspace/architecture-mindspace/architecture-mindspace.md` (status: draft)
**Date:** 2026-11-27

## Gate verdict

**Revise before finalize.** The spine is structurally sound and unusually strong on the local-store read path (AD-2/3/4/5/10/11 are a genuinely load-bearing set that closes the notes↔sync seam), but it fails the checklist on three counts: several claimed bindings are not enforced by the Rule that claims them (C3, C10, C7), the operational/environmental envelope the altitude owns is largely deferred or silent, and at least four structural dimensions are absent entirely — so the gate cannot pass as-is.

---

## 1. Coverage — Requirements R1–R18

All 18 requirements appear in the Capability→Architecture Map and each is named by at least one AD. **R1–R18 coverage passes.**

Two entries are technically governed but weakly so:

- **R5 (semantic search) → AD-3, AD-5, AD-7.** AD-3 ("every read path resolves from the local database") is the correct rule, but AD-3's own Binds list is `R8, R9, R12, C10` — it does **not** name R5. The map asserts AD-3 governs R5 while AD-3 disclaims R5. The AI epic and the notes epic can each read AD-3, see it does not bind them, and conclude it does not apply. Fix: add R5 to AD-3's Binds.
- **R12 (reinstall restore) → AD-7, AD-15, AD-16, AD-19.** None of those Rules mention restore. AD-11 mentions "a restore that maps rows to the wrong notes" in its *Prevents*, but its Rule only says ids are device-generated UUIDv7 and the cloud stores them verbatim. The restore *path* (how a reinstalling client learns the id space it must fetch — local wipe vs. partial wipe vs. id-range query) is decided nowhere. Fix: either add a rule to AD-11 covering restore-id discovery, or add a dedicated AD for restore.

## 2. Coverage — Constraints C1–C12

| Constraint | Governed? | Verdict |
|---|---|---|
| C1 secrets | AD-7, AD-15, AD-19 | Enforced |
| C2 no content in logs | AD-17 | Enforced |
| C3 no false E2EE claim | AD-16 (binds C3) | **Not enforced** — see F1 |
| C4 Keystore | AD-19 | Enforced |
| C5 layer separation / server-backed AI | AD-7 + paradigm | Enforced |
| C6 phone-only target | AD-20 | Enforced |
| C7 laptop-constrained dev loop | AD-20 (binds C7) | **Not enforced** — see F4 |
| C8 exact credit text | AD-13, AD-14 | Weakly enforced — see F7 |
| C9 native splash, no delay | AD-14 | Enforced |
| C10 no fake implementations | AD-3, AD-8, AD-10, AD-18 (bind C10) | **Not enforced** — see F2 |
| C11 BMAD method | none | Ungoverned (process, arguably out of scope) — F11 |
| C12 preserve existing code | none | Ungoverned (process, arguably out of scope) — F11 |

**Ungoverned in substance: C3, C7, C10.** Nominally bound but unenforced. C11, C12 bound by nothing.

---

## 3. Enforceability — per AD

| AD | Rule checkable? | Prevents its divergence? | Note |
|---|---|---|---|
| AD-1 SDK floor | Yes — `pubspec.yaml` diff | Yes | Hard floor, but see F9 (contradicts CLAUDE.md) |
| AD-2 drift, pure domain | Yes — import check | Yes | Good; "domain never names either" is not literally checkable since `drift` appears in the Stack, but the intent is checkable by import lint. Minor. |
| AD-3 SQLite source of truth | Yes | Yes | Binds list omits R5 (above) |
| AD-4 one transaction | Yes | Yes | Strong |
| AD-5 one schema owner | Yes | Yes | Strong, but see F5 (migration/versioning) |
| AD-6 BLoC/Cubit | Yes — lint for `setState`/second package | Yes | "no `setState`-driven business logic" is checkable in review |
| AD-7 one proxy | Partly | Yes | See F6 — the auth-forwarding contract is not specified |
| AD-8 proposals | Yes | Yes | Strong |
| AD-9 conflict keeps both | **No** | Partly | See F3 |
| AD-10 idempotent drain | Yes | Yes | Strong |
| AD-11 UUIDv7 | Yes | Yes | But see F5 / R12 |
| AD-12 voice → note path | Yes | Yes | Strong |
| AD-13 design tokens | Partly | Yes | "No widget hardcodes a colour" is checkable by lint; "font size" and "padding" is broad — a reviewer can call it, a linter cannot. Acceptable as a review rule, but flag the token *source* is unspecified. |
| AD-14 native splash | Yes — XML diff | Yes | Good |
| AD-15 `--dart-define` only | Yes | Yes | Good |
| AD-16 RLS | Yes — server-side test | Yes | Good; but it does not enforce C3 |
| AD-17 logging facade | Partly | Yes | "one logging facade" is checkable by import lint; "no call site passes a note body" is a review rule. Acceptable. |
| AD-18 typed errors | Yes | Yes | Good |
| AD-19 permissions + Keystore | Yes — manifest diff | Yes | Good |
| AD-20 ABI + device | Yes | Yes | Good |

**Aspiration vs constraint:** AD-9's Rule ("keeps both versions and records the resolution", "a documented fallback") contains at least four unquantified nouns — *surviving version*, *recoverable form*, *tells the user*, *documented fallback*. Two builders can both obey it and produce incompatible UX: one shows a toast, one shows a full-screen conflict screen with a diff. No shape, no storage location, no schema for the retained copy. This is the clearest enforceability failure in the spine.

**Over-broad:** AD-7's "the proxy host owns routing, auth forwarding, request-logging policy and error shape" names four responsibilities but specifies none of the four contracts. Two different provider adapters (AI, voice) inside the same host can each pick a different auth-forwarding scheme and a different error envelope — and the spine offers no rule they both obey. See F6.

---

## 4. The two-independently-built-units test

### notes ↔ offline-sync — **CONTAINS A HOLE (F3, F5)**
Both epics can obey AD-4 ("write and enqueue in one transaction"), AD-10 ("idempotent, resumable"), and AD-5 ("notes owns the schema") and still diverge on:
- **What an outbox entry contains.** AD-10 says "keyed on the entry id" but never says the entry carries the operation, the entity id, the payload, a base version, or a tombstone for deletes. Notes may enqueue `{op: 'upsert', note}`; sync may expect `{entity_id, version, payload}`. Neither AD forbids the other.
- **Delete semantics.** A delete is a local write. Does it enqueue a tombstone entry? AD-4 says every write enqueues, so presumably yes — but nothing states the tombstone shape, and the initiative's own open question records "what is the sync conflict policy for deletions" as unresolved.
- **Version/ordering.** Nothing states what "the entry id" is or how the drain orders two edits to the same note (outbox insertion order vs. `updated_at`). Two builders can pick differently and produce divergent final cloud state.

Both notes and sync must agree on the outbox row schema, the operation vocabulary, and the ordering rule. None is fixed. **This is load-bearing.**

### cloud-account ↔ ai-intelligence — **CONTAINS A HOLE (F6)**
The cloud epic owns the proxy host; the AI epic owns the AI adapter inside it. AD-7 assigns ownership but specifies no interface. They can disagree on:
- **Auth forwarding.** Does the app send the Supabase JWT to the proxy, and does the proxy verify it with the Supabase project? Does the proxy use the service-role key to call Supabase, or the user's own token? The answer changes the proxy's runtime config, its route auth middleware, and whether the AI epic can test locally.
- **Error shape.** AD-18 demands "typed and recoverable" errors crossing layer boundaries, but the proxy's error envelope is undefined. AI can return `{error: {code, message}}`; voice can return `{message, details}`. AD-7 says the host owns "error shape" but never states it — and the host is built by a different builder than the adapters.
- **Timeout / retry / partial-failure contract.** AI summarize of a 10k-word note vs. 3-second speech clip have wildly different latency budgets. Nothing states a timeout policy or a retry contract, and AD-7's ownership assignment means the *proxy* builder must choose, while the *adapter* builders must live with it — without the spine having fixed it.

### ai-intelligence ↔ voice-capture — **CONTAINS A HOLE (F6, F8)**
Same proxy-contract hole as above, plus:
- **Transcript vs. note text handling.** Voice sends audio (or text) to the proxy; AI sends note text. Both are "note content or derived from it" under C2/AD-17. But the *proxy's* logging policy is owned by the cloud epic, and the adapters are owned by AI/voice. If the cloud builder implements a log-redaction policy that covers JSON bodies but not multipart audio uploads, the voice adapter's audio passes through unredacted — and no AD catches it, because AD-17 governs *the app's* call sites, not the proxy's.

### foundation ↔ device-hardening — **HOLDS, with one caveat**
The seams here are well-covered: AD-19 (manifest, Keystore), AD-20 (ABI, device, no `abiFilters`), AD-14 (native splash), and the Deferred row on release signing. Both epics are bound by the same ADs and the two shared touch points (Gradle signing config, launch theme) are named in the epic files. The caveat: AD-20 says "Flutter 3.35+ defaults to armeabi-v7a, arm64-v8a, x86_64" — the spine's own Stack says Flutter 3.50.1, so that is consistent, but the *build.gradle.kts* still has `minSdk = flutter.minSdkVersion` while the Stack pins `Android minSdk 24`. The spine does not say whether `minSdk` must be made explicit or may stay on the Flutter default — a small but real fork between the foundation epic (which owns the Gradle host) and the hardening epic (which owns release config). Medium.

---

## 5. Deferred safety

| Deferred item | Load-bearing at this altitude? |
|---|---|
| Rich-text editor interaction model + storage format | **Yes — borderline.** The *format* binds to the note schema, which AD-5 says the notes epic owns, and AD-2 fixes the schema ownership. But the notes epic ships the schema and the *voice* epic (AD-12) writes a transcript through the same create-note use case, and the *AI* epic (AD-8) applies a proposal through the same path. If the format is chosen after the schema ships, every epic that already wrote rich text must migrate. The spine says "revisit when the notes epic is refined" — that is roughly right, but the *decision record* must be pinned before any epic outside notes writes content. Recommend tightening to "must be pinned before the first epic outside notes writes a note." |
| Semantic search mechanism | No — AD-3 + AD-5 already fix "local index, owned by notes". Deferred item is a genuine implementation choice. Acceptable. |
| FTS5 vs LIKE + index layout | No — AD-3/AD-5 fix the ownership and locality. Acceptable. |
| Proxy hosting / deployment / monitoring / cost ceiling | **Yes — load-bearing.** AD-7 says the app holds the proxy base URL from `--dart-define`; where that proxy *lives* determines its TLS identity, its auth configuration, its cost ceiling, and whether "one proxy" is even one process or two (a second region, a staging copy). More importantly: the spine's own "Deployment and environments" line says "the server-side proxy is a separate deployable" — the *deployable* is asserted but its *runtime, region, and failure behaviour* are not, and the AI and voice epics cannot be finished without them (the spine's own Open Questions admit this). A builder who chooses a different runtime, a different deploy target, or a different auth-verification mechanism will not violate any AD. Medium-to-high. |
| Release signing keystore storage + release pipeline | No — the constraint (real key, never debug, never committed) is fixed. Acceptable. |
| Application id + launcher icon | No — genuinely a naming decision. But note it contradicts the epic file's "Done when" for foundation, which already requires "not `com.example.flutter101`". Medium inconsistency (see F9). |
| Sync conflict arbitration (user vs app) | **Yes — partially load-bearing.** AD-9 fixes that the outcome is not silent and both versions survive. But *who decides* determines the shape of the conflict UI and whether a conflict-resolution entity exists in the local schema (AD-5: notes owns all tables). If the answer is "the user resolves", a conflict table and a conflict screen are needed; if "the app chooses", they are not. The notes epic may ship the schema before this is answered. The spine defers it to "before the sync epic is refined", but the *schema* decision belongs to the notes epic, which comes earlier in the build order. **The deferral has the wrong revisit trigger.** |

---

## 6. Silence — structural dimensions entirely absent

The checklist calls out "every dimension the altitude owns is decided, deferred, or an open question — a whole dimension left silent is a finding."

**Entirely absent (not decided, not deferred, not an open question):**

1. **Test strategy / verification contract.** The spine says nothing about how an epic proves its ADs are obeyed. There is no rule that an AD's Rule must have a corresponding check (unit test, lint, device check). For a spine whose Rules are the contract, the absence of "how Rules are checked" is a genuine gap: AD-4's one-transaction rule and AD-16's RLS rule are both checkable only if someone says to check them. **High.**
2. **Accessibility.** R14 explicitly requires "accessible colour"; AD-13's Prevents mentions "hardcoded colours" but its Rule says nothing about contrast ratios, minimum tap targets, or semantics. There is no a11y AD. This is a whole dimension at this altitude (the design system is an initiative-level deliverable, and the spine owns the design system via AD-13). **High.**
3. **Localisation.** `lib/l10n/` appears in the Structural Seed; the Stack table has no `intl`/`flutter_localizations`; there is no AD, no convention, and no Deferred row. Two builders can hardcode English strings in one epic and route through ARB in another. **High** (it is an explicit directory in the seed with no rule behind it).
4. **Migration / schema versioning strategy.** AD-5 assigns *ownership* of the schema but states no migration *mechanism*: no drift schema-version policy, no "migrations are append-only, never edited", no "a migration is never shipped without a test", no statement of what happens on a schema-version mismatch. Two builders could produce incompatible drift migration chains against the same schema version number. Also note the notes epic's "Done when" requires "migrations that run on an existing install without losing data" — an unpinned requirement the spine does not govern. **High.**
5. **Background execution & Android process death.** The outbox drain, the voice recorder, and the AI proposals all imply work outliving a UI frame. Nothing says whether the drain runs in a `WorkManager` job, a foreground service, or an app-lifecycle callback — and on Android 14 (API 34) background execution is restricted and process death is routine. AD-10 says the drain is "resumable" but does not say what makes it resume. A notes-epic builder and a sync-epic builder can both obey AD-10 and ship a drain that only runs while the UI is alive (never draining) versus one that uses WorkManager (draining). **High** — and it is also an unstated divergence point inside AD-10 itself.
6. **Backup / restore detail.** R12 is claimed by four ADs (see §1) but no Rule covers the restore path — see the R12 finding. **High.**
7. **Feature-flagging.** Absent. No rule for enabling a half-built feature, and no rule against a builder shipping a stub behind a flag (which C10 forbids but nothing enforces structurally). **Medium.**
8. **Observability / telemetry.** AD-17 forbids logging content, but the spine never says what *is* logged or where it goes — no rule that the logging facade emits to a named sink, no rule that sync/AI failures surface a correlation id, and no rule that the proxy's observability is bounded by the same redaction policy as the app's (F6). "Operational envelope" is where this bites. **Medium.**
9. **Notification / push.** Absent. Probably correctly out of scope for an offline-first personal app — but the checklist requires silence to be *decided*, not absent. **Low.**
10. **Error taxonomy.** AD-18 says "named exception types" but the spine names *no* error types and no taxonomy (e.g. offline / permission-denied / auth-expired / conflict / provider-unavailable). Two epics could each invent `AuthFailure` and `AuthenticationException` and both obey AD-18 literally. **High** — this is a direct two-units-divergence hole, and AD-18 is the AD that claims to prevent exactly that ("two builders inventing incompatible error shapes"). AD-18's *Prevents* names the divergence its *Rule* does not prevent.
11. **Device-hardening measurement.** R18 requires "without a crash or a stalled frame"; no AD states a frame-budget or crash-rate threshold, so "not a stalled frame" has no acceptance criterion. **Medium.**

---

## 7. Factual / Stack table

- Every package named in an AD, convention, diagram, or Deferred row that *should* be pinned is in the Stack table. Checked: `get_it` (diagram + seed), `drift`/`sqlite3`/`drift_flutter` (AD-2, Stack), `sqflite` (Stack only — AD-2 bans `sqlite3_flutter_libs` but `sqflite` itself remains in the Stack with no AD saying whether it is used at all, given AD-2 says the local store is "drift over sqflite"), `flutter_secure_storage` (AD-19), `flutter_quill`/`quill_native_bridge` (Deferred), `speech_to_text` (Open Questions), `connectivity_plus` (Stack only — **never named in any AD**, yet the drain's trigger depends on it), `go_router` (Stack only — no AD owns routing/navigation; `features/home` and `features/about` are in the Capability map but `features/home` is **not** in the Structural Seed), `record` (Stack only — no AD names the recorder, and AD-19 governs `RECORD_AUDIO` but not the capture mechanism), `path_provider` (Stack only), `freezed`/`json_serializable`/`build_runner` (Stack only — AD-6 requires "sealed classes" but does not say freezed is the generator; two builders could hand-roll sealed classes or use different generators), `supabase_flutter` (Stack only — AD-16 governs the *schema* but not the client library or how auth session persistence interacts with `flutter_secure_storage`).

**Findings:**
- **F10 (medium):** `connectivity_plus`, `go_router`, `record`, `path_provider`, `freezed`, `json_serializable`, `build_runner`, `supabase_flutter`, and `sqflite` are pinned in the Stack but **no AD, convention, or map row governs them** — a pinned version that no rule protects is a version two builders can disagree about. Most load-bearing of these: `record` (the recorder), `go_router` (navigation), `freezed`/`build_runner` (the sealed-state generator AD-6 assumes).
- **F10b (medium):** `features/home` and `features/about` appear in the Capability→Architecture Map but are absent from the Structural Seed's `lib/features/` listing, and `features/cloud` appears in the map (R11/R12 row) but not in the seed either (the seed has `features/auth`). The map and the seed disagree about the module layout — and `features/cloud` vs `features/auth` is exactly the naming fork two builders would resolve differently (the cloud epic owns the *proxy host*, which is server-side, not a `features/` directory at all).

## 8. Brownfield ratification

The spine is written against the existing scaffold and mostly ratifies it. Checked against `android/app/src/main/AndroidManifest.xml`, `values/styles.xml`, `values-night/styles.xml`, `android/app/build.gradle.kts`, `android/gradle.properties`, `pubspec.yaml`:

- **Ratifies:** launch theme exists in both `values/` and `values-night/` (AD-14 ✓), `android:exported="true"` only on the launcher activity (AD-19 ✓ — the rule is satisfiable as-is), `applicationId = "com.example.flutter101"` and `namespace` both need to move (Deferred ✓), release `signingConfig = signingConfigs.getByName("debug")` matches the Deferred row ✓.
- **F9 (high):** AD-1 requires `sdk: ^3.14.0` and Flutter 3.50.1 / Dart 3.14.0. The project's `CLAUDE.md` (the spine's own declared source) records the **verified** toolchain as Flutter 3.32.8 / Dart 3.8.1 and states "`sdk: ^3.8.1` in `pubspec.yaml`" as the verified state. The spine does not contradict the *code* (`pubspec.yaml` still says `^3.8.1`, so AD-1 is a forward-looking change, not a contradiction) — but it does silently supersede a documented fact in CLAUDE.md without saying so, and the two documents now disagree about what the toolchain *is*. For a spine that declares CLAUDE.md a source, this is an unresolved contradiction in the sources. Fix: state in AD-1 that the toolchain in CLAUDE.md and `.metadata` must be updated in the same change, and name the upgrade path.
- **F9b (medium):** AD-19 requires `android:allowBackup="false"`, but the current manifest has no `android:allowBackup` attribute at all — and CLAUDE.md's own "Android specifics" section documents `allowBackup` nowhere, while the brief requires "cloud backup". The spine's rule and the ticket's R12 (cloud backup) sit in tension: Android auto-backup is off, so "restore after reinstall" depends *entirely* on the Supabase mirror existing. That dependency is real and load-bearing but is stated nowhere.
- **F9c (low):** `android/gradle.properties` sets `-Xmx8G -XX:MaxMetaspaceSize=4G` on an 8 GB machine, and CLAUDE.md explicitly says to lower this locally if the machine thrashes. The spine binds C7 (laptop constraint) but its AD-20 Rule says nothing about it. Two builders on the same repo could set different Gradle heaps. The spine also says "no parallel agents" is a constraint but the spine's own process assumes parallel reviewers.

---

## 9. Findings list (severity assigned)

### Critical

**F1 — C3 (no false end-to-end-encryption claim) is bound but not enforced.**
*Section:* AD-16, Binds `C3`.
*Problem:* AD-16's Rule is entirely about RLS policies; it contains no rule about how the app describes its own security, so four epics can each claim "encrypted" in About/marketing/onboarding copy while the spine's Rule is satisfied.
*Fix:* Add an explicit Rule to AD-16 — e.g. "no user-facing string asserts end-to-end encryption of note content; the security description states transport encryption and server-enforced access control only" — and make it checkable by a string scan of `lib/` and `assets/`.

**F2 — C10 (no fake implementations, verified on device) is bound by four ADs and enforced by none.**
*Section:* AD-3, AD-8, AD-10, AD-18 all list C10 in Binds.
*Problem:* None of those four Rules says anything about truthfulness or device verification, so a builder can satisfy AD-3/8/10/18 with a hardcoded placeholder behind a "real" repository interface and the spine is technically obeyed.
*Fix:* Either add one AD whose Rule is "a feature is marked complete only after a check on device `R58T34N6ARH`; placeholder data is allowed only behind an explicit `Fake*` implementation in test code, never in `lib/`", or move C10 into a stated Convention with the same wording and stop listing it as a Binds on unrelated ADs.

**F3 — AD-9 (conflict resolution) is an aspiration, not an enforceable rule, and it is the seam between two independently built epics.**
*Section:* AD-9.
*Problem:* "the surviving version", "in a recoverable form", "tells the user which version won" and "a documented fallback" are unquantified, so notes and sync can each satisfy AD-9 while producing incompatible conflict UX and incompatible storage for the retained copy.
*Fix:* Pin the conflict contract: name the retained-copy storage (a `conflicts` table owned by notes under AD-5, or a `conflict` column on the note row), the detection rule (per-device version counter compared to the server's, or `updated_at`), the user-visible surface (a named screen and a sync-status state), and state whether the retained copy is user-visible.

**F4 — C7 (laptop-constrained dev loop) is bound but not enforced; the operational/environmental envelope is largely deferred.**
*Section:* AD-20, Deferred, Structural Seed closing line.
*Problem:* AD-20's Rule covers ABI and device target only; nothing fixes the Gradle heap, the one-build-at-a-time rule, the no-Docker rule, or the no-background-server rule, and "Deployment and environments" is a single sentence that asserts the proxy is "a separate deployable" without naming its runtime, region, TLS identity, auth-verification mode, or failure behaviour — the dimension the checklist explicitly calls out as the one a domain-focused draft skips.
*Fix:* Split the envelope into its own AD: name the proxy host's runtime and deploy target, how it verifies the Supabase JWT, its timeout/retry contract, its cost ceiling, and the environments (local dev against which Supabase project, staging, production); and add a convention row fixing the Gradle JVM heap and the one-build-at-a-time/no-Docker dev loop.

### High

**F5 — No migration or schema-versioning strategy (AD-5 assigns ownership but no mechanism).**
*Section:* AD-5, Consistency Conventions.
*Problem:* Two builders can write incompatible drift migration chains against the same schema version — one appending a migration, one editing a shipped one — and the notes epic's own "Done when" requires "migrations that run on an existing install without losing data" with no rule behind it.
*Fix:* Extend AD-5's Rule with: "migrations are append-only and never edited once shipped; schema version increments by exactly one per migration; a migration ships with a test that opens a database at the previous version and asserts the upgrade preserves existing rows."

**F6 — The proxy contract (AD-7) is owned but unspecified, and it is a three-way seam (cloud ↔ AI ↔ voice).**
*Section:* AD-7.
*Problem:* AD-7 assigns the proxy four responsibilities (routing, auth forwarding, request-logging policy, error shape) without fixing any of them, so the cloud builder's host and the AI/voice builders' adapters can each pick a different auth-forwarding scheme, error envelope, timeout, and redaction rule for JSON bodies versus multipart audio.
*Fix:* Add the contract as data, not prose: a table of routes (method, path, request shape, response shape, error envelope, timeout), the auth-forwarding rule (app sends the Supabase access token; proxy verifies against the Supabase project; provider credentials live only in proxy env), and a single error envelope schema shared by every adapter.

**F7 — AD-18 prevents "two builders inventing incompatible error shapes" but its Rule forbids only *unnamed* exception types.**
*Section:* AD-18.
*Problem:* "named exception types" is satisfied by any name, so `AuthFailure` and `AuthenticationException` coexist and both obey AD-18; the same applies to AD-13's token set, whose source is unspecified.
*Fix:* Name the error taxonomy in the spine (a fixed list of failure kinds — offline, permission denied, auth expired, conflict, provider unavailable, unknown — with the canonical exception type and the canonical UI state for each) and state that `core/` exports exactly that list.

**F8 — Background execution and Android process death are unaddressed, and they undercut AD-10.**
*Section:* AD-10, Structural Seed.
*Problem:* Nothing states whether the drain runs in a WorkManager job, a foreground service, or an app-lifecycle callback, so notes and sync can both obey AD-10's "resumable" wording while one ships a drain that never runs when the app is backgrounded and the other ships one that does; on API 34 background execution is restricted and process death is routine.
*Fix:* Add a Rule to AD-10 naming the execution substrate (Android WorkManager with a periodic and an expedited request, or an explicit statement that the drain is foreground-only), the trigger, and the guarantee that a pending outbox is never lost to process death.

**F9 — AD-1 silently contradicts the spine's own declared source (CLAUDE.md) about the verified toolchain.**
*Section:* AD-1 vs. CLAUDE.md "Environment".
*Problem:* CLAUDE.md records Flutter 3.32.8 / Dart 3.8.1 / `sdk: ^3.8.1` as the *verified* toolchain; the spine requires Flutter 3.50.1 / Dart 3.14.0 / `sdk: ^3.14.0` with no statement that the two documents are updated together, leaving the sources disagreeing about the toolchain of record.
*Fix:* State in AD-1 that the upgrade is accompanied by updating `pubspec.yaml`, `CLAUDE.md` § Environment and `.metadata` in the same change, and name the upgrade path from 3.32.8.

**F10 — Restore (R12) is claimed by four ADs and governed by none.**
*Section:* AD-11, Capability→Architecture Map row R11/R12.
*Problem:* No Rule says how a reinstalling client discovers the id space it must fetch — and because Android auto-backup is disabled by AD-19, the Supabase mirror is the *only* restore source, which the spine never states.
*Fix:* Extend AD-11 with the restore contract: on sign-in the client enumerates the user's notes by id from the server and imports them as new local rows with their original device-generated ids, and no local state survives the uninstall.

**F11 — Accessibility is a whole dimension, and the spine owns the design system that would deliver it.**
*Section:* AD-13, Capability→Architecture Map (R14).
*Problem:* R14 explicitly requires "accessible colour", but AD-13's Rule says only "no widget hardcodes a colour" — nothing fixes a contrast ratio, a minimum tap target, or a semantic-label policy, so the design-system epic and every consumer epic can diverge on accessibility.
*Fix:* Add an accessibility Rule to AD-13 (or a dedicated AD): token pairs must meet a stated WCAG 2.2 AA contrast ratio in both themes, interactive targets are at least 48dp, every control carries a semantic label, and the theme's two colour ramps are validated by a test.

**F12 — Localisation has a directory in the Structural Seed and no rule, no Stack entry, and no Deferred row.**
*Section:* Structural Seed `lib/l10n/`, Stack.
*Problem:* Two builders can hardcode English strings in one epic and use ARB/`intl` in another, with nothing to say which, and the Stack table pins no localisation tooling.
*Fix:* Add a Convention row — "all user-facing strings live in `lib/l10n/` and are referenced via generated `AppLocalizations`; no literal user-facing string in `lib/`" — and pin `flutter_localizations` and `intl` in the Stack.

### Medium

**F13 — Error-UI / offline-state contract.** AD-3 requires reads never to block on the network, but no Rule states that the sync-status surface and the "read while offline" surface are the *same* read model, so the home epic can render a network-empty state while the notes epic renders a cached one. Fix: state that every list read renders from the local query and that "no local data yet" is a distinct, named state from "offline".

**F14 — Delete/tombstone semantics are ungoverned.** A delete is a local write; AD-4 implies it enqueues an entry, but no AD fixes the tombstone shape, and the initiative's own open question records deletion-conflict policy as unresolved. Fix: state that deletes enqueue a tombstone outbox entry carrying the id and the delete timestamp, and add the deletion-conflict rule to AD-9.

**F15 — The Stack pins nine packages no rule governs** (`connectivity_plus`, `go_router`, `record`, `path_provider`, `freezed`, `json_serializable`, `build_runner`, `supabase_flutter`, `sqflite`). A pinned version no rule protects is a version two builders can disagree about — most consequentially `record` (the recorder) and `freezed`/`build_runner` (the generator AD-6's "sealed classes" assumes). Fix: either give each an owning AD or remove it from the Stack.

**F16 — `sqflite` is in the Stack while AD-2 says the local store is "drift over sqflite"** — the spine never says whether `sqflite` is a direct dependency or only drift's transitive one. Fix: state that `sqflite` is not a direct dependency and the app reaches SQLite only through drift.

**F17 — The Capability map and the Structural Seed disagree on module layout.** The map names `features/home` and `features/cloud`; the seed lists `features/auth` and neither `home` nor `cloud`. The cloud epic owns a *server-side* deployable, which is not a `lib/features/` directory at all. Fix: reconcile the two — rename the map's `features/cloud` to the server-side proxy project, and add `features/home` and `features/about` to the seed.

**F18 — No rule on where the sealed-state / code generation boundary sits.** AD-6 requires sealed classes but does not say freezed is the generator, where generated files live, or whether they are committed. Fix: pin freezed + build_runner as the only generators, put generated output beside its source, and commit it.

**F19 — The application id deferral conflicts with the foundation epic's "Done when".** The Deferred row says the id is chosen "when the foundation epic is refined", but the foundation epic's Done-when already requires the app to build "under the Mindspace application id, not `com.example.flutter101`" — the id cannot be deferred past an epic that requires it. Fix: change the revisit trigger to "before the first build that installs on the device", or drop the deferral and record the id as an AD.

**F20 — The Gradle heap in `android/gradle.properties` (-Xmx8G) contradicts the spine's binding of C7.** Fix: AD-20's Rule should name the heap, or the spine should record that the local override is uncommitted and not part of the shared config.

**F21 — R18 has no acceptance criterion.** "No crash or a stalled frame" has no threshold; no AD names a frame budget or a crash-rate gate. Fix: state a frame budget and a release gate.

**F22 — Feature-flagging absent.** Nothing says how a half-built epic is enabled, and nothing structurally prevents a stub behind a flag (C10 has no rule). Fix: state that no feature ships behind a flag; a feature is either in or out, and an incomplete feature is absent from the UI.

**F23 — Observability is negative-only.** AD-17 forbids content in logs but nothing says what *is* emitted or where. Fix: name the sink (logcat in debug, a bounded redaction-checked store or nothing in release), the structured fields allowed, and a rule that the proxy's redaction covers multipart audio as well as JSON.

**F24 — The Capability map lists `paradigm` as a "Governed by" value for R1/R2**, but paradigm is not a rule with a check. Fix: point R1/R2 at AD-2/AD-11 only, or state what the paradigm enforces for them.

**F25 — AD-2's "the domain never names either" is not literally checkable**, since the paradigm mandates the domain define repository interfaces while AD-2 also says the data layer implements them "over drift" — a builder who reads the domain's interface file next to the drift import needs to know which side is which. Fix: name the namespace (`lib/features/*/domain/` imports only `package:mindspace/core/`).

### Low

**F26 — C11 (BMAD method) and C12 (preserve existing code / never terminate processes) are bound by no AD, convention, or Deferred row.** Both are process constraints arguably outside an architecture spine's remit, but the spine claims to bind the ticket, so the omission should be explicit. Fix: add a one-line note that C11 and C12 are governed by the BMAD workflow and `CLAUDE.md` § Environment, not by this spine.

**F27 — Notification/push is absent entirely.** Probably correct for scope, but silence should be a decision. Fix: add a Deferred row stating notifications are out of scope for this initiative.

**F28 — AD-14's Rule says "the credit text", not the exact literal string.** C8 requires the exact text "Designed & Built by Prize" and forbids a full name or an invented brand. AD-13 and AD-14 both bind C8 but neither states the literal. Fix: quote the exact string in AD-14's Rule and add "no other creator name or studio brand appears in the splash or About".

**F29 — AD-13's "no widget hardcodes a font size or padding value" is a review rule, not a lint rule.** Acceptable, but flag that the token *source* (a `Tokens` class? a `ThemeExtension`?) is unspecified, so two builders may create two token sets behind one name. Fix: name the token container.

**F30 — AD-7 assigns each provider adapter to "the epic that uses it", but the AI epic and voice epic each also need the *host* to exist first.** The dependency order between "the cloud epic ships the host skeleton" and "the AI epic adds its adapter" is not fixed. Fix: state that the cloud epic ships the host with route scaffolding and a stub route per adapter before the AI/voice epics begin.

---

## Summary table

| ID | Severity | Area | One-line issue |
|---|---|---|---|
| F1 | critical | AD-16 / C3 | E2EE-claim prohibition bound but unenforced |
| F2 | critical | AD-3/8/10/18 / C10 | No-fake-implementation constraint bound by four ADs, enforced by none |
| F3 | critical | AD-9 | Conflict resolution is an aspiration; notes↔sync seam diverges |
| F4 | critical | AD-20 / Deferred | C7 and the operational envelope unenforced or deferred |
| F5 | high | AD-5 | No migration/schema-versioning strategy |
| F6 | high | AD-7 | Proxy contract owned but unspecified — cloud↔AI↔voice seam |
| F7 | high | AD-18 / AD-13 | Unnamed error types and token sources let builders diverge |
| F8 | high | AD-10 | Background execution / process death unaddressed |
| F9 | high | AD-1 | Contradicts CLAUDE.md's verified toolchain without a migration step |
| F10 | high | AD-11 / R12 | Restore path governed by no Rule |
| F11 | high | AD-13 / R14 | Accessibility dimension absent |
| F12 | high | Seed / Stack | Localisation directory with no rule and no pinned tooling |
| F13–F25 | medium | various | 13 medium findings |
| F26–F30 | low | various | 5 low findings |

**Totals: 4 critical, 8 high, 13 medium, 5 low.**
