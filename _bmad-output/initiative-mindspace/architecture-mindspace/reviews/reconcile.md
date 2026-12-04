# Reconcile — tickets vs spine

## Verified (re-confirmed, not re-derived)

1. Requirement coverage is perfect: R1–R18 are each claimed by exactly one epic's `covers`. No double-claims, no gaps, no unknown ids.
2. Constraint coverage is complete: every one of C1–C12 binds at least one spine AD. C1→AD-7/15/19, C2→AD-17, C3→AD-16/21, C4→AD-19, C5→AD-7/24, C6→AD-19/20, C7→AD-20/24/25, C8→AD-13/14, C9→AD-13/14, C10→AD-3/8/18/22/25, C11→AD-25, C12→AD-25.
3. `tickets.py status` reports no cycles, no order_conflict, no unpinned_after, no undeclared_after.
4. `lint_spine.py` reports 0 findings.
5. The spine is now an adopted companion of the initiative AND of all seven epics (frontmatter `companions:` + a References line per epic).
6. The stale "sqflite accessed through the drift-style typed layer" assumption in the initiative and epic-notes has been converted to a dated Decision matching AD-2.
7. C7's build-loop rule has been added as a Must-not-change line in all seven epics.

**Caveat on items 1–4:** items 1 and 2 are re-confirmed from the `covers` lists and the AD `Binds:` fields as read. Items 3 and 4 are tool outputs that were not re-run here; they are taken as given.

---

## A. Epic vs spine divergences

### epic-app-foundation — App foundation and design system
- **Epic says:** "The native Android launch theme shows the Mindspace identity with the exact text 'Designed & Built by Prize' near the bottom, legible at any screen size, in both light and dark themes, during real startup and without an artificial delay." (Done when)
- **Spine says:** "The stock scaffold ships all four files, but the night theme currently resolves to the same flat-white `@drawable/launch_background`, so the dark variant and its own drawable are foundation-epic deliverables rather than existing state." (AD-14)
- **Verdict:** CONSISTENT — but STALE in specificity. The epic's Done-when requires a *dark* splash; the spine adds that the dark drawable does not exist yet and must be authored (`values-night/styles.xml` + a dark `launch_background`). The epic never says the dark drawable is a deliverable, so a builder could satisfy "both light and dark themes" by reusing the flat-white drawable under the night theme and pass the Done-when.
- **Proposed fix:** add to Done when: "— and the night theme resolves to its own dark `launch_background` drawable, not the flat-white light one (AD-14)."
- **References ADs claimed:** AD-1, AD-6, AD-13, AD-14, AD-15, AD-17, AD-18, AD-19, AD-20, AD-22, AD-23, AD-25.
- **Additional check:** AD-23 (accessibility floor) is claimed but the epic's Done-when has no contrast/target-size/semantic-label line; AD-25 (measurable release gate) is claimed but the Done-when has no 60 fps / 32 ms frame line. Both are claimed-by-reference only, never turned into a Done-when criterion. **Verdict: STALE.** The a11y floor and the frame budget are discharged in epic-device-hardening (which does own AD-23? — no, it does not; see below). Fix: add "— and every foreground/background pair in both themes meets WCAG 2.2 AA contrast (4.5:1 body, 3:1 large text and meaningful graphics), interactive targets are at least 48×48 dp, and every icon-only control carries a semantic label; a theme validation test asserts the contrast ratios (AD-23)."

### epic-notes — Notes and local storage
- **Epic says:** "The semantic index table exists and is written to from the start, but nothing queries it until the AI epic." (Boundaries)
- **Spine says:** "the notes epic owns the schema, including the outbox and semantic index tables. Every later epic's storage needs arrive as a request to that owner." (AD-5)
- **Verdict:** STALE. The spine's Deferred table says the semantic-search *mechanism* is deferred and "The choice still binds to the note schema" for rich text; the notes epic therefore owns the *shape* of the semantic index table and the rich-text storage format. The epic's boundary says the index table exists and is written to "from the start" but never fixes the storage format of rich text (which is the notes epic's decision) nor the index layout (FTS5 vs LIKE, also notes-epic-owned per the spine's Deferred row). An unnamed "semantic index table" with an unspecified layout is an unowned assumption.
- **Proposed fix:** add to Boundaries: "— the semantic index table's storage layout (FTS5 vs LIKE, and the embedding columns) and the rich-text storage format are decided by this epic; the AI epic arrives with a request to that owner (AD-5, spine Deferred: 'Full-text search mechanism (FTS5 vs LIKE) and the index's storage layout')."
- **AD-2 divergence (the important one):** the epic's Done-when line — "The local schema holds the notes, the outbox and the semantic index tables, with migrations that run on an existing install without losing data." — does not name drift. The Notes Decision line does (line 64: "the local database is drift over sqflite, and `sqflite` is not a direct dependency"). The Done-when says "local SQLite" throughout and never forbids a direct `sqflite` import. **Verdict: STALE.** A builder reading only Done-when + Boundaries could reach for `sqflite` directly. Fix: add to Boundaries: "— the local store is drift; `sqflite` is not a direct dependency and the app reaches SQLite only through drift (AD-2)."
- **AD-11 divergence:** the epic claims AD-11 but the Done-when never states that a note carries a **device-generated UUIDv7** primary key identical on device and in the cloud. **Verdict: STALE.** The whole downstream (cloud restore, sync idempotency, conflict retention) depends on the id scheme being fixed here. Fix: add to Done when: "— every note carries a device-generated UUIDv7 primary key; the id is minted on the device and never reassigned (AD-11)."
- **AD-4 divergence:** the epic claims AD-4 but the Done-when says only "Every write is durable: after the app is killed and relaunched, the note is still there with its content intact." The spine's AD-4 is stronger and the note-creation path is the unit the voice epic reuses: "the repository layer performs the entity write and the outbox enqueue in one transaction. No code path writes an entity without enqueueing; no code path enqueues without writing. A delete enqueues a tombstone entry carrying the note id and the delete timestamp." The epic's Done-when has no transaction-atomicity criterion and no tombstone criterion at all — but the epic's own Boundaries say "The outbox table exists and is written to from the start". **Verdict: STALE (understated).** Fix: add to Done when: "— every local write and its outbox entry land in one transaction, and a delete enqueues a tombstone carrying the note id and the delete timestamp (AD-4)."

### epic-cloud-account — Cloud account and backup
- **Epic says:** "The server-side AI and speech proxy host exists and is reachable with the same auth the app uses, exposing the routes the AI and voice epics call, with a request-logging policy that never writes note content, tokens or transcript text." (Done when)
- **Spine says:** "The cloud epic ships the host with route scaffolding and one stub route per adapter before the AI and voice epics begin, so neither adapter epic waits on the host being finished." (AD-7) and "The proxy contract is one route table shared by every adapter: each route names a method, a path, its request and response shape, and its timeout. Every route returns the same error envelope — `{ "error": { "code": <string>, "message": <string>, "retryable": <bool> } }` — and every route verifies the caller's Supabase JWT before dispatch. The host logs route, status and duration only; request and response bodies are never logged, for JSON routes and for multipart audio routes alike." (AD-7)
- **Verdict:** STALE (understated on two load-bearing points). The epic never says the host ships **stub routes per adapter** (the spine makes this the precondition that unblocks AI and voice), and never fixes the **single error envelope** and the **JWT verification on every route** — the epic says "reachable with the same auth the app uses" where the spine says every route *verifies the caller's Supabase JWT before dispatch*. Nor does the epic mention the multipart audio logging carve-out, which is the case voice capture hits.
- **Proposed fix:** add to Done when: "— the host ships with route scaffolding and one stub route per adapter (AI and speech) so neither adapter epic waits on it, every route verifies the caller's Supabase JWT before dispatch, every route returns the same error envelope `{ "error": { "code", "message", "retryable" } }`, and no request or response body is logged — JSON or multipart audio (AD-7)."
- **AD-19 divergence:** the epic claims AD-19 but its Done-when says only "Session tokens are held in Android Keystore-backed secure storage, never in plain preferences or plain files." AD-19 names the exact trap: "`supabase_flutter` 2.18.3 defaults its session `LocalStorage` to `shared_preferences`, so the cloud epic must construct the `SupabaseClient` with an explicit `flutter_secure_storage`-backed `LocalStorage` — a client built with the default writes access and refresh tokens to plain preferences." **Verdict: STALE.** A builder who "uses flutter_secure_storage" without the explicit `LocalStorage` override silently passes the Done-when and violates AD-19. Fix: add: "— the `SupabaseClient` is constructed with an explicit `flutter_secure_storage`-backed `LocalStorage`; the `supabase_flutter` default (`shared_preferences`) is never used (AD-19)."
- **AD-16 / RLS:** consistent — the epic already requires the server to refuse a cross-user request. Good.
- **AD-21:** consistent — the epic states transport encryption and server-enforced access control only, no E2EE claim.

### epic-offline-sync — Offline-first synchronisation
- **Epic says:** "The drain is observed running on the physical phone with the network genuinely toggled, not simulated in a test." (Done when)
- **Spine says:** "The drain runs as a WorkManager job, triggered by connectivity change, by app resume and by a periodic interval, so it continues after the app process is killed on Android 14." (AD-10) and "the `dataSync` type stays off unless a later requirement proves an expedited worker necessary." (AD-10)
- **Verdict:** CONFLICT (understated + one point contradicts the spine's explicit non-goal). The epic claims AD-10 but the Done-when never names WorkManager, never names the three triggers, and never says the drain survives process death — which is the entire reason the spine chose a background job. Separately, the epic's Boundaries line "Conflict resolution keeps both versions. Last-write-wins is a documented fallback for a case where a merge is impossible, never a silent drop." omits AD-9's requirement that the fallback **is recorded in the `conflicts` table like any other resolution** and that the `conflicts` table is **owned by the notes epic** (AD-5). The epic's Boundary "This epic consumes the local outbox table and the remote note table; it creates neither" is therefore incomplete — the `conflicts` table is a third notes-owned table the epic writes.
- **Proposed fix:** add to Done when: "— the drain is a WorkManager job triggered by connectivity change, by app resume and by a periodic interval, and it keeps draining after the app process is killed on Android 14 (AD-10)." Add to Boundaries: "— the drain runs as a WorkManager job and the `dataSync` foreground-service type stays off; a periodic worker that claims and drains the queue satisfies the requirement (AD-10)." Amend the conflicts Boundary to: "— Conflict resolution keeps both versions; the survivor is written to the live note and the other version is retained in the notes-owned `conflicts` table carrying the note id, both versions, both timestamps and the resolution taken; last-write-wins is a documented fallback for a case where a merge is impossible, never a silent drop, and a fallback is recorded in the `conflicts` table like any other resolution (AD-9)."
- **AD-9 visibility under-stated:** the epic's Done-when says "the app tells the person which version won and that a conflict occurred" but never says the retained copy is **user-visible** (AD-9: "the sync status surfaces a conflict count, and the note detail shows the retained version for review"). The epic's Done-when does require the home screen's Synchronization status to show the real state, but not a **conflict count**, and not that the **note detail** shows the retained version. **Verdict: STALE.** Fix: add to Done when: "— the retained version is user-visible: the sync status surfaces a conflict count and the note detail shows the retained version for review (AD-9)."
- **AD-11:** claimed, and the epic's Done-when doesn't state that the cloud stores the device id verbatim and never generates a competing id. It does carry AD-11 in References but the criteria don't mention id handling at all — except that the conflict retained copy must carry the note id (which I am adding above). Acceptable once the AD-9 line lands.

### epic-ai-intelligence — AI intelligence
- **Epic says:** "An approved task proposal becomes a real task the person can see again later; an approved tag proposal becomes a real tag on the note." (Done when) and "Must not change: a note's content is unchanged by any AI proposal until the person approves that proposal." (Boundaries)
- **Spine says:** "AI output is held as a pending proposal. Approval converts it into an ordinary local write that enqueues an outbox entry like any other." (AD-8)
- **Verdict:** STALE (the mechanism is missing). The epic never says that an approved proposal goes through **the ordinary local write path** and **enqueues an outbox entry**. The requirement "the app never blocks a read on a network call" (R8) and AD-3's "The network only ever writes *into* the local database, through the outbox drain" both depend on it. Without the criterion, a builder could implement "approve" as a direct write to the local table without an outbox entry — which AD-8 explicitly prevents ("a second write path bypassing the outbox").
- **Proposed fix:** add to Done when: "— approving a proposal converts it into an ordinary local write through the same repository path as any other write, enqueuing an outbox entry like any other; there is no second write path that bypasses the outbox (AD-8)."
- **AD-3:** consistent — "Semantic search queries the local index, so it answers from local data and does not wait on a network call for the note list."
- **AD-5:** claimed and the Boundaries line "Touch point: the semantic index table — owned by the notes epic, queried and written here." matches AD-5's "Every later epic's storage needs arrive as a request to that owner." Consistent.
- **AD-7:** the Done-when says "The AI service layer calls the server-side proxy; no provider SDK is embedded in the Flutter application and no provider key exists in the app." Consistent with AD-7. But AD-7 also says "The proxy host owns routing, auth forwarding, request-logging policy and error shape" and "Each provider adapter inside it is owned by the epic that uses it" — the epic's Boundaries correctly say it owns the adapter. Consistent.
- **AD-15:** claimed but the epic has no config criterion; the `--dart-define` config surface is delivered by epic-app-foundation. Not a divergence in this epic — but the AD is claimed here without being exercised. Minor: acceptable, but note it.
- **Semantic-search mechanism (Deferred):** see section C.

### epic-voice-capture — Voice capture
- **Epic says:** "Touch point: the note repository interface — owned by the notes epic, used here to save the confirmed transcript." (Boundaries)
- **Spine says:** "the confirmed transcript is written by the ordinary create-note use case, which enqueues an outbox entry like any other write." (AD-12)
- **Verdict:** STALE. The epic's own Decision (line 64) says "a confirmed transcript is saved through the same repository path as a typed note" — repository *path*, not the *use case*. AD-12 names the create-note **use case** specifically. The distinction matters: the use case is where the outbox enqueue is guaranteed (AD-4). A repository-interface call can be made without the use case's invariants. Also the epic never states that the save enqueues an outbox entry.
- **Proposed fix:** change the Decision line to: "— a confirmed transcript is written by the ordinary create-note use case, which enqueues an outbox entry like any other write, so voice-captured notes are first-class notes, not a separate kind of thing (AD-12)." And amend the Boundaries touch point to "— Touch point: the ordinary create-note use case — owned by the notes epic, used here to save the confirmed transcript."
- **AD-7 multipart logging:** the epic's Done-when says "Transcript text is never written to a log." AD-7 adds the multipart-audio carve-out ("request and response bodies are never logged, for JSON routes and for multipart audio routes alike"). The epic does not mention the audio body at all. **Verdict: STALE.** Fix: add to Done when: "— Transcript text and the recorded audio body are never written to a log, on JSON routes and on multipart audio routes alike (AD-7, AD-17)."
- **AD-19:** the epic claims AD-19 but its Done-when never mentions the `RECORD_AUDIO` manifest declaration — although its Boundaries do say "The `RECORD_AUDIO` permission is added to the manifest here and nowhere else." That covers it. Consistent.
- **AD-18:** consistent — "With permission denied, the screen explains why the microphone is needed and offers to open the app's settings" matches `PermissionDeniedException` → "permission rationale surface".
- **Wrong Must-not-change line:** the epic's Boundaries carry "Must not change: a note's content is unchanged by any AI proposal until the person approves that proposal." That is an **AI-epic** rule (AD-8), copied verbatim into the voice epic, which has no AI proposals. It is harmless but it is a copy-paste error and it does not restate the voice epic's own must-not-change rule. **Verdict: STALE / copy-paste.** Fix: replace that line with "Must not change: a note's content is unchanged by any AI proposal until the person approves that proposal." → "Must not change: nothing is saved from a raw transcription; only the confirmed, edited transcript becomes a note (AD-12)." — or simply delete it if the epic already states the rule in Done when/Boundaries above (it does: "The transcript is editable and confirmed before it is saved. Nothing is saved straight from a raw transcription.").

### epic-device-hardening — Device hardening and release readiness
- **Epic says:** "The app starts on the phone without a crash, and the everyday flows it supports do not stall a frame visibly." (Done when)
- **Spine says:** "a release candidate passes when `dart analyze --fatal-infos` is clean, `flutter test` passes, the whole tracer path is walked on `R58T34N6ARH` in a release build, and the app holds a 60 fps frame budget on that device for the note list, the note editor and the home screen — measured over a 30-second scroll, with no frame exceeding 32 ms. Any crash during the walk fails the gate." (AD-25)
- **Verdict:** STALE / under-specified (and this is the most consequential of the section-A findings). "do not stall a frame visibly" is **not measurable**, and AD-25's purpose is explicitly "Prevents: a release cut on 'it felt fine'". The epic claims AD-25 in References but its Done-when carries none of AD-25's numbers: no 60 fps, no 32 ms ceiling, no 30-second scroll, no named screens (note list, note editor, home screen), no "any crash during the walk fails the gate".
- **Proposed fix:** replace the Done-when bullet "The app starts on the phone without a crash, and the everyday flows it supports do not stall a frame visibly." with: "— The app holds a 60 fps frame budget on `R58T34N6ARH` in a release build for the note list, the note editor and the home screen, measured over a 30-second scroll, with no frame exceeding 32 ms. Any crash during the tracer walk fails the gate (AD-25)."
- **AD-20 divergence:** the epic claims AD-20 but has **no criterion at all** for it. AD-20 says "`build.gradle.kts` sets no custom `abiFilters`… the invariant is that the project declares none — `armeabi-v7a` is already in Flutter's default set, which is what the 32-bit target device needs." The epic's Boundaries says "Optimisation targets the actual device — a Samsung SM-A135F on Android 14 with 32-bit arm — not a desktop or emulator profile" — this asserts the *intent* but not the *invariant* (no custom `abiFilters` list). A builder could add an `abiFilters` list excluding armeabi-v7a and break the 32-bit target while satisfying the epic. **Verdict: STALE.** Fix: add to Done when: "— `android/app/build.gradle.kts` declares no custom `abiFilters` — neither in `defaultConfig` nor in `buildTypes`/`productFlavors` — so the app keeps Flutter's default `armeabi-v7a`, `arm64-v8a` and `x86_64` set and installs and runs on the 32-bit device (AD-20)."
- **AD-1:** the epic claims AD-1, which binds **all epics** and says "the toolchain is upgraded to Flutter 3.50.1 / Dart 3.14.0 **before the first package is added, not mid-epic**". Only epic-app-foundation and epic-device-hardening claim AD-1. **Verdict: STALE (placement).** The upgrade is the foundation epic's first action (per CLAUDE.md and the spine); epic-app-foundation is where it belongs and it does claim AD-1 but has no Done-when criterion for it. Fix in epic-app-foundation: add to Done when: "— `pubspec.yaml` declares `sdk: ^3.14.0` and the toolchain is upgraded to Flutter 3.50.1 / Dart 3.14.0 before the first package is added — `pubspec.yaml`, `CLAUDE.md` § Environment, `.metadata`, `android/settings.gradle.kts`, `android/gradle/wrapper/gradle-wrapper.properties` and the Java target in `android/app/build.gradle.kts` move in one change, with `sourceCompatibility`/`jvmTarget` at `JavaVersion.VERSION_17`; `flutter pub get` resolves and `dart analyze` is clean before the next package lands (AD-1)."
- **AD-22:** consistent — "Every feature the app claims is exercised on the physical phone in a release build, and each one is confirmed working there before it is called done." and "Any feature not actually working on the phone is recorded as unfinished rather than presented as done." However AD-22 also forbids **feature flags** ("No feature ships behind a feature flag: a feature is either in the build and working, or absent from the UI entirely") and forbids placeholders in `lib/`. The epic's Done-when has no flag criterion. **Verdict: STALE (partial).** Fix: add: "— no feature ships behind a feature flag; a feature is either in the build and working, or absent from the UI entirely (AD-22)."
- **AD-24:** the epic claims AD-24 but the only AD-24 content in it is the C7 build-loop Must-not-change line. AD-24's other half — the proxy deployment envelope (single deployable, Supabase edge runtime, TLS-only, JWT verification per route, provider keys in the deployment environment and never in the repository) — is not restated here and is owned by epic-cloud-account, which also claims AD-24 but restates none of it in its Done-when either. **Verdict: STALE in both.** Fix in epic-cloud-account: add to Done when: "— the proxy is a single deployable on the Supabase project's edge runtime, reachable only over TLS, with its provider keys in the deployment environment and never in the repository (AD-24)."
- **AD-23 not claimed:** AD-23 binds R13, R14, R15 — the accessibility floor. epic-app-foundation claims AD-23 (see above) but no epic carries the *contrast-ratio validation test* as a Done-when criterion. There is no test owner for "A theme validation test asserts the contrast ratios, so a token change that breaks one fails the suite". **Verdict: GAP.** Fix in epic-app-foundation (owner of the design system): add the theme-validation-test criterion quoted above.
- **Signing keystore (Deferred):** see section C.

---

## B. Open questions — resolved vs still open

| Initiative question | Answered by the spine? | Action (which epic, which line) |
|---|---|---|
| Which Supabase project and credentials back the cloud; is one already provisioned? | **No — still open.** The spine's own Open Questions list carries it verbatim: "Which Supabase project and credentials back the cloud, and does the team already have one provisioned? The cloud, sync, AI and voice epics cannot be finished without it." The spine does **not** contradict the initiative; it restates it. | Keep open. Consistent duplicate in three places: initiative Notes (line 108), epic-cloud-account Notes (line 66), spine Open Questions. **Recommendation:** leave the epic's copy (epic-cloud-account Notes line 66) as the operative one and mark the initiative's copy as restated by the spine rather than deleting it — the spine's Open Questions section is where an unanswered question belongs. No edit strictly required; the epic line is not stale, it is a live question the epic itself owns. |
| Which speech-to-text service backs voice capture? | **Partially — the spine reframes it but does not answer it.** The spine's Open Questions says "`speech_to_text` on-device recognition depends on Google Speech Services being present and enabled on the device, and on a per-language offline speech pack that is not installed by default on many devices. On a stock Samsung SM-A135F this is a real risk for a voice-first offline-first app. Whether the offline pack is present is a device state to verify on hardware, not a package property." The spine's Stack pins `speech_to_text 7.5.0` — an on-device recognition package — which is *a* provider choice the spine has made in the stack while leaving the initiative's "which service" question nominally open. | **Stale/contradictory in one direction.** epic-voice-capture Notes line 65: "Open question: which speech-to-text service backs voice capture — the brief requires speech-to-text but names no provider, and the answer changes the AI service layer's shape." The spine's Stack table pins `speech_to_text 7.5.0` and AD-24 says the proxy is a separate deployable owning the provider adapter — so the *shape* (server-side adapter behind the proxy) is settled by AD-7/AD-24, only the provider identity is open. **Fix — epic-voice-capture Notes line 65:** replace with: "Open question: which speech-to-text provider sits behind the proxy adapter — the on-device `speech_to_text 7.5.0` recognition path in the spine's stack, or a hosted provider. The adapter shape behind the proxy is settled (AD-7, AD-24); the offline speech pack's presence on `R58T34N6ARH` must be verified on hardware (spine Open Questions)." |
| Who resolves a sync conflict — the user or the app? | **No — the spine explicitly defers it.** Spine Deferred row: "Sync conflict arbitration — whether the user resolves or the app chooses … who *decides* the survivor is a product question the brief leaves open." **The spine does not contradict the initiative; it repeats it as a Deferred item.** | Keep open in epic-offline-sync Notes line 63 (the owning epic). The initiative's copy (line 110) is now duplicated in the spine's Deferred table. **Recommendation:** keep the epic line (it owns the question), and the initiative line can stay as-is — it is not wrong, but it is a third copy. Optional: mark the initiative's line as "restated by the spine's Deferred table". |
| Is the AI assistant a chat surface over the note collection or a set of per-note actions? | **No — the spine is silent.** No AD, no Deferred row, no Open Question mentions the assistant's shape. | Keep open in epic-ai-intelligence Notes line 66. **This is a genuine unreconciled gap:** the spine binds R4 and lists `features/ai` as owning `Task, Proposal`, and R13 requires a home-screen entry for "AI assistant" — but neither the spine nor the epic says what the assistant *is*. The spine's Structural Seed gives `features/ai/` no presentation entry point distinct from per-note actions. **Recommendation:** this question should be added to the spine's Open Questions (it currently is not there), because the spine claims to be authoritative for R4 and cannot be silent on the shape of the thing the home screen names. |
| What is the sync conflict policy for deletions (deleted on one device, edited on another)? | **No — the spine is silent.** AD-4 defines the tombstone ("A delete enqueues a tombstone entry carrying the note id and the delete timestamp"); AD-9 defines conflict detection on `updated_at` and content difference — neither says what happens when the remote is a tombstone and the local is an edit. No Deferred row covers it. | Keep open in epic-offline-sync Notes line 64. **Genuine gap in the spine:** AD-4's tombstone and AD-9's detection rule do not compose into a stated delete-vs-edit policy. **Recommendation:** add to the spine's Deferred table (or an AD) a row: "Delete-vs-edit conflict policy — how a remote tombstone interacts with a locally edited note"; the spine's AD-9 currently under-specifies this. |

**Summary for section B:** 3 of the 5 initiative questions are **still open and correctly mirrored** (Supabase provisioning, conflict arbitration, AI assistant shape — the last two not yet mirrored into the spine's own Open Questions). 1 (speech-to-text provider) is **partially answered** by the spine's stack pin and by AD-7/AD-24's adapter shape — the epic's copy is stale. 1 (delete-vs-edit policy) is **genuinely absent from the spine** and should be added there. **No question is silently contradicted by the spine.**

---

## C. Deferred dependencies

| Deferred item | Epics depending on it | Acknowledged in the epic? |
|---|---|---|
| Rich-text editor interaction model and storage format (flutter_quill delta JSON vs Markdown vs HTML) | **epic-notes** (R1 — "rich-text content is preserved across those operations"; Done-when "rich-text content survives a close-and-reopen with formatting intact"). Indirectly **epic-voice-capture** (a transcript is saved as a rich-text note). | **Partially.** epic-notes Notes line 65: "Open question: the rich-text editor's format and interaction model are not chosen; the brief asks for rich-text editing without specifying the editor or how formatting is stored." The *question* is acknowledged. **But the spine says the choice binds to the note schema and the spine's Consistency Conventions say "Rich-text content is stored in one declared format, chosen with the notes epic" — the epic's Done-when never says the format is declared and fixed before the schema migration is written.** This is the "build on an unowned assumption" case: the Done-when "The local schema holds the notes, the outbox and the semantic index tables, with migrations that run on an existing install without losing data" can be satisfied with an undeclared content format. **Fix:** add to epic-notes Done when: "— the rich-text storage format is declared and fixed before the note schema migration is written (one format, chosen by this epic; spine Consistency Conventions)." Also note the spine's Deferred row already narrows the candidate to `flutter_quill 11.6.0` as "the leading candidate" with an arm32-safe bridge — the epic's Open question should say so rather than "not chosen" flatly. |
| Semantic search mechanism — provider embeddings via the proxy vs a local on-device model | **epic-ai-intelligence** (R5, "finds notes by meaning against the local index") and **epic-notes** (owns the semantic index table the choice binds to). | **Acknowledged as an open question, but the table shape is unowned.** epic-ai-intelligence Notes line 67: "Open question: which AI provider sits behind the proxy, and whether semantic search uses that provider's embeddings or a local embedding model on the 32-bit arm device." **However the spine's Deferred row says the choice is revisited "when the AI epic is refined" while the *table it binds to* is notes-owned — and epic-notes' Boundaries says only "The semantic index table exists and is written to from the start, but nothing queries it until the AI epic", with no mention that its layout is coupled to an unresolved AI-epic decision. **Fix in epic-notes:** add to Boundaries: "— the semantic index table's columns and storage layout are agreed with the AI epic before this epic's schema migration is written, because the spine defers the semantic-search mechanism (provider embeddings vs a local on-device model) to the AI epic's refinement and the index layout binds to this epic's schema (AD-5, spine Deferred)." |
| Full-text search mechanism (FTS5 vs LIKE) and the index's storage layout | **epic-notes** only (R3 — "searched by keyword"). | **NOT acknowledged at all.** epic-notes has no Open question, no Boundary and no Done-when line about FTS5 vs LIKE. The spine's Deferred row says "The constraint that the index is owned by the notes epic and queried locally is fixed here" and "Revisit when: the notes epic is refined" — i.e. the spine has assigned this decision to epic-notes, and epic-notes does not know it holds it. **This is the clearest "unowned assumption" in the tree.** **Fix:** add to epic-notes Notes: "Open question: the full-text search mechanism (FTS5 vs LIKE) and the index's storage layout are not chosen; the spine defers this to the notes epic's refinement (spine Deferred)." And add to Boundaries: "— the local index layout is fixed by this epic; the search mechanism choice (FTS5 vs LIKE) is made here, before the migration is written." |
| Proxy monitoring, alerting and cost ceiling | **epic-cloud-account** (owns the proxy host, per AD-24). | **NOT acknowledged.** epic-cloud-account has no Open question about monitoring/alerting/cost. The spine's Deferred row says "The proxy's runtime, TLS identity, auth mode and route contract are fixed by AD-7 and AD-24; only the operational monitoring arrangement is open" and "Revisit when: the Supabase project exists" — which couples it to the still-open Supabase provisioning question. **Fix:** add to epic-cloud-account Notes: "Open question: proxy monitoring, alerting and the cost ceiling are not arranged; the runtime, TLS identity, auth mode and route contract are fixed by AD-7/AD-24, and the operational arrangement is revisited once the Supabase project exists (spine Deferred)." |
| Release signing keystore storage and backup location, and the release pipeline | **epic-device-hardening** (R18 — "ships as a release build signed with a real key"). | **Acknowledged, and consistent with the spine.** epic-device-hardening Notes line 64: "Open question: the release keystore does not exist yet — it must be generated, backed up and kept out of version control, which needs a decision about where it is stored." The spine's Deferred row says "the constraint is fixed (a real key, never the debug key, never committed); the operational arrangement needs a human decision" — the same position. **Consistent; no edit required.** Note the epic's Done-when says "the debug keystore is not part of the release" and the Boundary says "The release signing key and the debug symbol files are never committed" — both match. |
| The application id string and launcher icon | **epic-app-foundation** (Done-when: "The app builds, installs and launches on device `R58T34N6ARH` under the Mindspace application id, not `com.example.flutter101`"). | **Acknowledged as an open question, but the Done-when is unfalsifiable without it.** epic-app-foundation Notes line 69: "Open question: the exact Mindspace application id and the launcher icon are not chosen; a `com.example` id and the default Flutter icon both contradict the premium product the brief describes." The spine's Deferred row says the same and "Revisit when: the foundation epic is refined". **Two gaps:** (a) the spine's Deferred row names **only** the application id and launcher icon — it does not mention that the app-foundation epic's Done-when hard-codes the *negative* ("not `com.example.flutter101`") but never names a positive id, so the criterion can be met by any non-`com.example` string including a placeholder; (b) **the launcher icon is a Done-when gap in its own right** — the epic's Done-when has no line requiring a Mindspace launcher icon at all, so the icon half of the deferred decision could be dropped silently. **Fix:** add to epic-app-foundation Done when: "— the launcher icon is a Mindspace icon, not the default Flutter icon" and change the first bullet to "— under the chosen Mindspace application id, recorded in the epic's Notes as a Decision once chosen, not `com.example.flutter101`." |
| Sync conflict arbitration — whether the user resolves or the app chooses | **epic-offline-sync** (R10) and **epic-notes** (owns the `conflicts` table the shape depends on). | **Acknowledged in epic-offline-sync, NOT in epic-notes.** epic-offline-sync Notes line 63 carries it, and its Boundary says "This epic does not decide who resolves a conflict when a person can — that question is open and its answer changes this epic's shape." **But epic-notes has no mention of it**, and the spine's Deferred row says "The `conflicts` table shape it depends on belongs to the notes epic, which ships earlier." So epic-notes owns the table whose shape depends on a question it does not know about. **Fix in epic-notes:** add to Notes: "Open question: the shape of the notes-owned `conflicts` table depends on the sync conflict arbitration decision (whether the user resolves or the app chooses), which the spine defers to before the notes epic is refined (AD-9, spine Deferred)." Add to Boundaries: "— the `conflicts` table is owned here; its columns are agreed with the sync epic before this epic's migration is written." |
| Test strategy per layer, and the coverage threshold per layer | **epic-notes** (revisit trigger) and, in practice, **every epic** — epic-app-foundation owns the design-system validation test (AD-23 contrast test), epic-device-hardening owns the release gate (AD-25 analyze + test). | **NOT acknowledged anywhere.** No epic carries an Open question or Boundary about per-layer test strategy or coverage thresholds. The spine's Deferred row says "The ECC project rule targets 80%+ line coverage on business logic; how that maps onto this app's layers is a story-level call" and "Revisit when: the notes epic is refined". **Fix:** add to epic-notes Notes: "Open question: the per-layer test strategy and the coverage threshold per layer are not set; the spine defers this to the notes epic's refinement, with 80%+ line coverage on business logic as the ECC baseline (spine Deferred)." And add to epic-app-foundation Done when: the AD-23 theme-contrast validation test (which is a specific test obligation the epic owns but does not state). |
| Push notifications and background reminders | None — explicitly out of scope. | **Correctly absent.** The initiative's Boundaries and the spine's Deferred row both exclude it ("Out of scope for this initiative — the brief asks for none, and a notification surface would need its own permission model"). No epic depends on it. **Consistent; no edit.** But note the interaction with AD-19: `workmanager_android` contributes `POST_NOTIFICATIONS` to the merged manifest, so the notification *permission* is present whether or not the feature is built — the manifest audit (AD-19) reads the merged manifest. Worth one line in epic-offline-sync or epic-app-foundation so nobody adds a notification rationale UI for a permission that arrives by manifest merge. Low severity. |

---

## D. Dependency order

### tickets.toml vs epic-file agreement

| Epic | `after` in epic file (frontmatter) | `after` in tickets.toml | Agree? |
|---|---|---|---|
| epic-app-foundation | `[]` | `after = []` | ✅ yes |
| epic-notes | `[epic-app-foundation]` | `after = [{ epic = 1, needs = "the renamed package id, Android manifest and shared design tokens" }, { epic = 1, needs = "the layer boundaries, the single state-management solution, the compile-time config surface and the logging policy" }]` | ✅ set-equal (both = {epic-app-foundation}); toml has 2 `needs` strings against 1 epic, the file has 1 bare slug. **The `needs` detail is lost in the epic file** — see "needs-strings that overreach" below. |
| epic-cloud-account | `[epic-app-foundation]` | `after = [{ epic = 1, needs = "the renamed package id and the app routing shell" }, { epic = 1, needs = "the layer boundaries, the single state-management solution, the compile-time config surface and the logging policy" }]` | ✅ set-equal |
| epic-offline-sync | `[epic-app-foundation, epic-notes, epic-cloud-account]` | `after = [{ epic = 1, ... }, { epic = 2, ... }, { epic = 3, ... }]` | ✅ set-equal |
| epic-ai-intelligence | `[epic-app-foundation, epic-notes, epic-cloud-account, epic-offline-sync]` | `after = [{ epic = 1, ... }, { epic = 2, ... }, { epic = 3, ... }, { epic = 4, ... }]` | ✅ set-equal |
| epic-voice-capture | `[epic-app-foundation, epic-notes, epic-cloud-account]` | `after = [{ epic = 1, ... }, { epic = 1, ... }, { epic = 2, ... }, { epic = 3, ... }]` | ✅ set-equal |
| epic-device-hardening | `[epic-app-foundation, epic-notes, epic-cloud-account, epic-offline-sync, epic-ai-intelligence, epic-voice-capture]` | `after = [{ epic = 1, ... }, { epic = 2, ... }, { epic = 3, ... }, { epic = 4, ... }, { epic = 5, ... }, { epic = 6, ... }]` | ✅ set-equal |

**No disagreements between the two `after` forms, and no cycles.** The slug form and the id form are consistent throughout.

### MISSING EDGE — the one real gap

**epic-voice-capture must also be `after` epic-offline-sync.**

- **Why:** epic-voice-capture's Done-when says "Saving writes a real note through the same repository path as a typed note, so it carries the same fields, **syncs the same way** and is searchable the same way." AD-12 says "the confirmed transcript is written by the ordinary create-note use case, which **enqueues an outbox entry** like any other write." A voice-saved note is an ordinary local write that must reach the cloud — the voice epic's "syncs the same way" claim is only observable once the sync epic exists. epic-voice-capture currently declares `after: [epic-app-foundation, epic-notes, epic-cloud-account]` and does **not** depend on epic-offline-sync, so the voice epic can be declared Done while "syncs the same way" is unobservable and untested.
- **Compare with epic-ai-intelligence**, which *does* declare `after: epic-offline-sync` with the rationale "the drained outbox, so a note is in the local index before it is queried". The same reasoning applies to voice capture's "syncs the same way".
- **Fix — epic-voice-capture frontmatter:** `after: [epic-app-foundation, epic-notes, epic-cloud-account]` → `after: [epic-app-foundation, epic-notes, epic-cloud-account, epic-offline-sync]`
- **Fix — tickets.toml epic-voice-capture:** add `{ epic = 4, needs = "the drained outbox, so a voice-saved note syncs the same way a typed note does" }` to the `after` list.
- **Severity: HIGH.** This is the only genuinely missing dependency edge in the tree.

### needs-strings that overreach (name something the upstream Done-when does not deliver)

| tickets.toml entry | Upstream epic | Overreach? |
|---|---|---|
| epic 3 → "the server-side AI proxy and its auth" | epic-cloud-account | **No.** epic-cloud-account Done-when: "The server-side AI and speech proxy host exists and is reachable with the same auth the app uses, exposing the routes the AI and voice epics call." Delivered. |
| epic 4 → "the server-side proxy host" | epic-cloud-account | **No.** Delivered by the same line. |
| epic 6 → "the server-side speech-to-text proxy and its auth" | epic-cloud-account | **No.** The cloud epic's Done-when says "The server-side AI and speech proxy host exists … exposing the routes the AI and voice epics call." Delivered. |
| epic 5 → "the drained outbox, so a note is in the local index before it is queried" | epic-offline-sync | **Partially overreaching.** epic-offline-sync's Done-when delivers "the queue drains to the cloud automatically" — it drains *out*, it does not drain *in*. The phrase "a note is in the local index before it is queried" describes a **pull** (remote → local), which is **not** in epic-offline-sync's Done-when at all. The sync epic's Done-when only covers pushing local writes to the cloud and conflict resolution. **Remote-to-local pull / import is nowhere in any epic's Done-when** — yet AD-11 requires it ("On sign-in the client enumerates the user's remote notes by id and imports each under its original id"). This is a **coverage gap in the Done-when set**, surfaced by this `needs` string. See Summary item 9. |
| epic 2 → "the local note schema and the outbox table" | epic-notes | **No.** epic-notes Done-when: "The local schema holds the notes, the outbox and the semantic index tables". Delivered. |
| epic 5 → "the local note schema and the semantic index table" | epic-notes | **No.** Same line. Delivered. |
| epic 6 → "the note repository interface and note-creation path" | epic-notes | **Weakly delivered.** epic-notes Done-when does not name a "repository interface" or a "note-creation path" as a deliverable — it says "A note can be created, edited and deleted on the device" and its Boundary says "The domain layer is pure Dart". The *use case* named by AD-12 ("the ordinary create-note use case") is the thing voice capture actually needs and it is not named in epic-notes' Done-when. **Fix (pairs with the section-A voice finding):** name the create-note use case in epic-notes' Done-when. |
| epic 1 → "the renamed package id, Android manifest and shared design tokens" | epic-app-foundation | **Partially.** The renamed id is delivered; the **Android manifest** is not a Done-when deliverable of epic-app-foundation (its Done-when never mentions the manifest); the shared design tokens are delivered via "one reusable design system". **Fix:** add "the Android manifest" to epic-app-foundation's Done-when or drop it from the needs string. |
| epic 1 → "the layer boundaries, the single state-management solution, the compile-time config surface and the logging policy" | epic-app-foundation | **No.** Delivered by "The layer boundaries, the state-management solution, the compile-time config surface and the logging policy are written down and every later epic waits on them." |
| epic 2 → same string | epic-app-foundation | **No.** Same line. |
| epic 3 → "the renamed package id and the app routing shell" | epic-app-foundation | **Partially.** The renamed id is delivered; **the "app routing shell"** is not in epic-app-foundation's Done-when (its Done-when mentions the home screen and "route shell" only in the Description, not in a Done-when bullet). **Fix:** add a Done-when bullet for the route shell, or drop "the app routing shell" from the needs string. |
| epic 6 → "the Android manifest and design tokens" | epic-app-foundation | **Partially.** Same manifest gap; design tokens delivered. |
| epic 7 → "the debug signing config this epic replaces with a release key" | epic-app-foundation | **No, but circular in substance.** The debug signing config is the *current* scaffold state (`signingConfig = signingConfigs.getByName("debug")`), not something epic-app-foundation delivers. The `needs` string describes existing state as a dependency. Low severity — the relationship is real — but the wording treats the scaffold's current state as an upstream deliverable. |
| epic 7 → "notes working on the phone" / "sign-in and restore working on the phone" / "sync draining and conflict resolution working on the phone" / "AI proposals working on the phone" / "voice capture working on the phone" | epics 2–6 | **No.** Each of those epics has an explicit on-phone Done-when line ("The notes, outbox and index are all exercised on the physical phone"; "Sign-in, sign-out and restore are all exercised on the physical phone"; "The drain is observed running on the physical phone"; "A real note on the physical phone returns real proposals"; "A real spoken thought on the physical phone becomes a real, editable, saved note"). Delivered. |
| epic 4 → "the authenticated identity, the RLS-protected remote mirror and the server-side proxy host" | epic-cloud-account | **No.** epic-cloud-account Done-when delivers the remote note table + RLS, the proxy host, and sign-in/session. The sync epic does not actually need the **proxy host** — it writes to the remote note table directly via the Supabase client, not through the AI/speech proxy. **Overreach (minor):** the sync epic's needs string asks for the proxy host, which its Done-when never uses. Not harmful, but it creates a false impression that sync depends on the proxy. |

---

## E. References correctness

| Epic | Parent line R-range | Covers | Correct? |
|---|---|---|---|
| epic-app-foundation | "parent — `…initiative-mindspace.md`, Requirements R13–R17" | `["R13", "R14", "R15", "R16", "R17"]` | ✅ Correct. R13–R17 is exactly the covered set, contiguous, no extras. |
| epic-notes | "parent — `…initiative-mindspace.md`, Requirements R1–R3, R8" | `["R1", "R2", "R3", "R8"]` | ✅ Correct. R1–R3 plus R8; the non-contiguous R8 is correctly spelled out rather than written as a misleading range. |
| epic-cloud-account | "parent — `…initiative-mindspace.md`, Requirements R11–R12" | `["R11", "R12"]` | ✅ Correct. |
| epic-offline-sync | "parent — `…initiative-mindspace.md`, Requirements R9–R10" | `["R9", "R10"]` | ✅ Correct. |
| epic-ai-intelligence | "parent — `…initiative-mindspace.md`, Requirements R4–R5" | `["R4", "R5"]` | ✅ Correct. |
| epic-voice-capture | "parent — `…initiative-mindspace.md`, Requirements R6–R7" | `["R6", "R7"]` | ✅ Correct. |
| epic-device-hardening | "parent — `…initiative-mindspace.md`, Requirements R18" | `["R18"]` | ✅ Correct. Singular R, written as "Requirements R18" — no range, no error. |

**All seven parent lines match their `covers` sets exactly.** No epic references an R-id it does not cover, and none omits one it does.

**Secondary check — architecture References lines.** Every epic has an `architecture — …architecture-mindspace.md, AD-n, …` line. Comparing each epic's claimed ADs against the ADs that the spine's own Capability→Architecture Map assigns to the epic's capabilities:

- epic-app-foundation claims AD-1, AD-6, AD-13, AD-14, AD-15, AD-17, AD-18, AD-19, AD-20, AD-22, AD-23, AD-25. The map gives R13→AD-6/13/18/23, R14→AD-13/18/23, R15→AD-14/23, R16→AD-13/14/21, R17→AD-3/8/13/22. **AD-21 is missing from the epic's list** even though R16 (About section signature) is covered by this epic and the map assigns AD-21 (no E2EE claim) to R16. The epic's Boundaries happens to *not* carry the AD-21 statement (unlike epic-cloud-account, epic-offline-sync and epic-ai-intelligence, which all do). **Gap.** Fix: add AD-21 to epic-app-foundation's architecture References line and add a Boundary: "— the About section states plainly where a user's notes live and that the cloud service can read them; no string in `lib/` asserts end-to-end encryption of note content, in any language (AD-21)."
- epic-notes claims AD-2, AD-3, AD-4, AD-5, AD-8, AD-11, AD-18. The map gives R1/R2→AD-2/11, R3→AD-2/3/5, R8→AD-3/4. **AD-6 (state management) and AD-17 (logging) are not claimed** — acceptable, since epic-app-foundation owns those and notes "waits on them" per the tickets.toml needs string. **But epic-notes' Done-when/Boundaries never mention the logging facade** (AD-17) even though notes are the single largest source of content that must never be logged, and CLAUDE.md's constraint C2 explicitly names note content. **Minor gap.** Fix: add to epic-notes Boundaries: "— all logging goes through the one logging facade in `core/`, taking structured non-content fields; no call site passes a note body (AD-17)."
- epic-cloud-account claims AD-7, AD-11, AD-15, AD-16, AD-19, AD-24. The map gives R11/R12→AD-7/11/15/16/19/24. **Exact match.**
- epic-offline-sync claims AD-3, AD-4, AD-5, AD-9, AD-10, AD-11, AD-19. The map gives R9→AD-4/5/10, R10→AD-9/11. **AD-3 and AD-19 are extra but legitimate** (AD-3 for the offline read guarantee, AD-19 for permissions/keystore). No missing AD. ✅
- epic-ai-intelligence claims AD-3, AD-5, AD-7, AD-8, AD-15. The map gives R4→AD-7/8/15, R5→AD-3/5/7. **Exact match.** ✅
- epic-voice-capture claims AD-7, AD-12, AD-18, AD-19. The map gives R6→AD-7/12/19, R7→AD-18/19. **Exact match.** ✅
- epic-device-hardening claims AD-1, AD-20, AD-22, AD-24, AD-25. The map gives R18→AD-19/20/22/24. **AD-19 is missing from the epic's list** even though the map assigns it to R18. AD-19 covers the release-relevant manifest obligations (`android:exported="false"`, `android:allowBackup="false"`, merged-manifest permission audit including `workmanager_android`'s `POST_NOTIFICATIONS`/`FOREGROUND_SERVICE` contributions). A release-readiness epic that owns the merged-manifest audit should claim AD-19. **Gap.** Fix: add AD-19 to epic-device-hardening's architecture References line and add a Done-when bullet: "— the merged manifest is audited: `android:exported=\"false\"` on every non-launcher component, `android:allowBackup=\"false\"` on `<application>`, and the permissions the merged manifest actually carries (including those contributed by `workmanager_android`) are exactly the ones the built features need (AD-19)."

---

## Summary of required edits

Ordered. Each entry names the file and the exact change.

### 1. `tickets/epic-voice-capture/epic-voice-capture.md` — frontmatter `after` (MISSING EDGE, highest severity)
Change:
```
after: [epic-app-foundation, epic-notes, epic-cloud-account]
```
to:
```
after: [epic-app-foundation, epic-notes, epic-cloud-account, epic-offline-sync]
```

### 2. `tickets/tickets.toml` — epic-voice-capture `after` list
Change:
```toml
after = [
  { epic = 1, needs = "the layer boundaries, the single state-management solution, the compile-time config surface and the logging policy" },
  { epic = 1, needs = "the Android manifest and design tokens" },
  { epic = 2, needs = "the note repository interface and note-creation path" },
  { epic = 3, needs = "the server-side speech-to-text proxy and its auth" },
]
```
to:
```toml
after = [
  { epic = 1, needs = "the layer boundaries, the single state-management solution, the compile-time config surface and the logging policy" },
  { epic = 1, needs = "the Android manifest and design tokens" },
  { epic = 2, needs = "the note repository interface and note-creation path" },
  { epic = 3, needs = "the server-side speech-to-text proxy and its auth" },
  { epic = 4, needs = "the drained outbox, so a voice-saved note syncs the same way a typed note does" },
]
```

### 3. `tickets/epic-device-hardening/epic-device-hardening.md` — Done when (AD-25 measurement)
Replace the bullet:
```
- The app starts on the phone without a crash, and the everyday flows it supports do not stall a frame visibly.
```
with:
```
- The app holds a 60 fps frame budget on `R58T34N6ARH` in a release build for the note list, the note editor and the home screen, measured over a 30-second scroll, with no frame exceeding 32 ms. Any crash during the tracer walk fails the gate (AD-25).
```

### 4. `tickets/epic-device-hardening/epic-device-hardening.md` — Done when (new AD-20 bullet)
Insert after the bullet just replaced:
```
- `android/app/build.gradle.kts` declares no custom `abiFilters` — neither in `defaultConfig` nor in `buildTypes`/`productFlavors` — so the app keeps Flutter's default `armeabi-v7a`, `arm64-v8a` and `x86_64` set and installs and runs on the 32-bit device (AD-20).
```

### 5. `tickets/epic-device-hardening/epic-device-hardening.md` — Done when (new AD-22 bullet)
Insert after the AD-20 bullet:
```
- No feature ships behind a feature flag; a feature is either in the build and working, or absent from the UI entirely (AD-22).
```

### 6. `tickets/epic-device-hardening/epic-device-hardening.md` — References (add AD-19)
Change:
```
- architecture — `_bmad-output/initiative-mindspace/architecture-mindspace/architecture-mindspace.md`, AD-1, AD-20, AD-22, AD-24, AD-25
```
to:
```
- architecture — `_bmad-output/initiative-mindspace/architecture-mindspace/architecture-mindspace.md`, AD-1, AD-19, AD-20, AD-22, AD-24, AD-25
```

### 7. `tickets/epic-device-hardening/epic-device-hardening.md` — Done when (new AD-19 bullet)
Insert after the AD-22 bullet:
```
- The merged manifest is audited: `android:exported="false"` on every component that is not a launcher entry, `android:allowBackup="false"` on `<application>`, and the permissions the merged manifest actually carries (including those contributed by `workmanager_android`) are exactly the ones the built features need (AD-19).
```

### 8. `tickets/epic-app-foundation/epic-app-foundation.md` — Done when (new AD-1 bullet)
Insert as the first Done-when bullet:
```
- `pubspec.yaml` declares `sdk: ^3.14.0` and the toolchain is upgraded to Flutter 3.50.1 / Dart 3.14.0 before the first package is added — `pubspec.yaml`, `CLAUDE.md` § Environment, `.metadata`, `android/settings.gradle.kts`, `android/gradle/wrapper/gradle-wrapper.properties` and the Java target in `android/app/build.gradle.kts` move in one change, with `sourceCompatibility` and `jvmTarget` at `JavaVersion.VERSION_17`; `flutter pub get` resolves and `dart analyze` is clean before the next package lands (AD-1).
```

### 9. `tickets/epic-app-foundation/epic-app-foundation.md` — Done when (new AD-23 bullet, owns the theme validation test)
Insert after the design-system bullet ("Light and dark themes, typography, spacing, iconography, note-card styling, animations and the loading, empty and error states exist as one reusable design system, not per-screen one-offs."):
```
- Every foreground/background pair in both themes meets WCAG 2.2 AA contrast — 4.5:1 for body text and 3:1 for large text and meaningful graphics; interactive targets are at least 48×48 dp; every icon-only control carries a semantic label; and a theme validation test asserts the contrast ratios, so a token change that breaks one fails the suite (AD-23).
```

### 10. `tickets/epic-app-foundation/epic-app-foundation.md` — Done when (new AD-14 bullet, the dark splash drawable)
Insert after the splash bullet:
```
- The night theme resolves to its own dark `launch_background` drawable, not the flat-white light one; `values/styles.xml` and `values-night/styles.xml` select the matching light and dark backgrounds (AD-14).
```

### 11. `tickets/epic-app-foundation/epic-app-foundation.md` — Done when (new AD-21 bullet + AD-22 placeholder rule)
Insert after the "Every value the home screen shows is read from real stored data; no placeholder content is hardcoded." bullet:
```
- The About section states plainly where a user's notes live and that the cloud service can read them; no string in `lib/` asserts end-to-end encryption of note content, in any language (AD-21).
- Placeholder data exists only in `test/` and `integration_test/`; a `lib/` type named other than a `Fake*` returns no fabricated content, and a repository returns either real stored data or a typed failure (AD-22).
```

### 12. `tickets/epic-app-foundation/epic-app-foundation.md` — Done when (first bullet: name the chosen app id + launcher icon)
Replace:
```
- The app builds, installs and launches on device `R58T34N6ARH` under the Mindspace application id, not `com.example.flutter101`.
```
with:
```
- The app builds, installs and launches on device `R58T34N6ARH` under the Mindspace application id recorded in this epic's Notes as a Decision once chosen, not `com.example.flutter101`; `MainActivity.kt` and the namespace in `android/app/build.gradle.kts` move together.
- The launcher icon is a Mindspace icon, not the default Flutter icon.
```

### 13. `tickets/epic-app-foundation/epic-app-foundation.md` — Done when (new Android-manifest bullet)
Insert after the app-id bullet:
```
- The Android manifest is the app's own minimum set: `android:exported="false"` on every component that is not a launcher entry, and `android:allowBackup="false"` on `<application>` (AD-19).
```

### 14. `tickets/epic-app-foundation/epic-app-foundation.md` — References (add AD-21)
Change:
```
- architecture — `_bmad-output/initiative-mindspace/architecture-mindspace/architecture-mindspace.md`, AD-1, AD-6, AD-13, AD-14, AD-15, AD-17, AD-18, AD-19, AD-20, AD-22, AD-23, AD-25
```
to:
```
- architecture — `_bmad-output/initiative-mindspace/architecture-mindspace/architecture-mindspace.md`, AD-1, AD-6, AD-13, AD-14, AD-15, AD-17, AD-18, AD-19, AD-20, AD-21, AD-22, AD-23, AD-25
```

### 15. `tickets/epic-app-foundation/epic-app-foundation.md` — Notes (make the deferred decision's owner explicit)
Replace:
```
- Open question: the exact Mindspace application id and the launcher icon are not chosen; a `com.example` id and the default Flutter icon both contradict the premium product the brief describes.
```
with:
```
- Open question: the exact Mindspace application id and the launcher icon are not chosen; a `com.example` id and the default Flutter icon both contradict the premium product the brief describes. The spine defers this to the foundation epic's refinement; this epic must close it before its first release build, and the chosen id is recorded here as a Decision.
```

### 16. `tickets/epic-app-foundation/epic-app-foundation.md` — Boundaries (add the AD-21 rule)
Insert after the "The creator credit reads exactly 'Designed & Built by Prize'. No full name, no company or studio brand." bullet:
```
- The About section states plainly where a user's notes live and that the cloud service can read them; the app provides transport encryption and server-enforced access control and nothing more (AD-21).
```

### 17. `tickets/epic-notes/epic-notes.md` — Done when (new AD-11 bullet)
Insert as the first Done-when bullet:
```
- Every note carries a device-generated UUIDv7 primary key; the id is minted on the device, is identical on device and in the cloud, and is never reassigned (AD-11).
```

### 18. `tickets/epic-notes/epic-notes.md` — Done when (new AD-4 bullet)
Insert after the "Every write is durable: after the app is killed and relaunched, the note is still there with its content intact." bullet:
```
- Every local write and its outbox entry land in one transaction — no code path writes an entity without enqueueing, and no code path enqueues without writing; a delete enqueues a tombstone entry carrying the note id and the delete timestamp (AD-4).
```

### 19. `tickets/epic-notes/epic-notes.md` — Done when (new AD-2 bullet)
Insert after the "The local schema holds the notes, the outbox and the semantic index tables, with migrations that run on an existing install without losing data." bullet:
```
- The local store is drift; `sqflite` is not a direct dependency and the app reaches SQLite only through drift. `sqlite3_flutter_libs` is never added as a direct dependency; the domain layer names neither drift nor sqflite (AD-2).
```

### 20. `tickets/epic-notes/epic-notes.md` — Done when (new bullets: rich-text format declared + create-note use case named)
Insert after the AD-2 bullet:
```
- The rich-text storage format is declared and fixed before the note schema migration is written — one format, chosen by this epic — and the rich-text content survives a close-and-reopen with formatting intact (spine Consistency Conventions; spine Deferred: rich-text editor interaction model and storage format).
- The ordinary create-note use case is a named deliverable of this epic, and it is the path a voice-captured transcript is saved through (AD-12).
```

### 21. `tickets/epic-notes/epic-notes.md` — Boundaries (new bullets: index layout, conflicts table, logging)
Insert after the "The semantic index table exists and is written to from the start, but nothing queries it until the AI epic." bullet:
```
- The local index layout is fixed by this epic; the full-text search mechanism (FTS5 vs LIKE) is decided here, before the migration is written (spine Deferred: full-text search mechanism and the index's storage layout).
- The semantic index table's columns and storage layout are agreed with the AI epic before this epic's schema migration is written, because the spine defers the semantic-search mechanism (provider embeddings via the proxy vs a local on-device model) to the AI epic's refinement and the index layout binds to this epic's schema (AD-5, spine Deferred).
- The `conflicts` table is owned here; its columns are agreed with the sync epic before this epic's migration is written (AD-9, spine Deferred: sync conflict arbitration).
- All logging goes through the one logging facade in `core/`, taking structured non-content fields; no call site passes a note body (AD-17).
```

### 22. `tickets/epic-notes/epic-notes.md` — Notes (add the two unacknowledged deferred questions)
Insert after the rich-text open question:
```
- Open question: the full-text search mechanism (FTS5 vs LIKE) and the index's storage layout are not chosen; the spine defers this to the notes epic's refinement, and the choice binds to this epic's schema.
- Open question: the per-layer test strategy and the coverage threshold per layer are not set; the spine defers this to the notes epic's refinement, with 80%+ line coverage on business logic as the ECC baseline.
```

### 23. `tickets/epic-cloud-account/epic-cloud-account.md` — Done when (new AD-7 bullet)
Insert after the proxy-host bullet:
```
- The host ships with route scaffolding and one stub route per adapter — AI and speech — so neither adapter epic waits on the host being finished; every route verifies the caller's Supabase JWT before dispatch; every route returns the same error envelope `{ "error": { "code": <string>, "message": <string>, "retryable": <bool> } }`; and no request or response body is logged, for JSON routes and for multipart audio routes alike (AD-7).
```

### 24. `tickets/epic-cloud-account/epic-cloud-account.md` — Done when (new AD-19 bullet)
Replace:
```
- Session tokens are held in Android Keystore-backed secure storage, never in plain preferences or plain files.
```
with:
```
- Session tokens are held in Android Keystore-backed secure storage, never in plain preferences or plain files; the `SupabaseClient` is constructed with an explicit `flutter_secure_storage`-backed `LocalStorage` and the `supabase_flutter` default (`shared_preferences`) is never used (AD-19).
```

### 25. `tickets/epic-cloud-account/epic-cloud-account.md` — Done when (new AD-24 bullet)
Insert after the `--dart-define` bullet:
```
- The proxy is a single deployable on the Supabase project's edge runtime, reachable only over TLS, with its provider keys in the deployment environment and never in the repository (AD-24).
```

### 26. `tickets/epic-cloud-account/epic-cloud-account.md` — Notes (add the monitoring deferred question)
Insert after the Supabase open question:
```
- Open question: proxy monitoring, alerting and the cost ceiling are not arranged; the runtime, TLS identity, auth mode and route contract are fixed by AD-7 and AD-24, and the operational arrangement is revisited once the Supabase project exists (spine Deferred).
```

### 27. `tickets/epic-offline-sync/epic-offline-sync.md` — Done when (new AD-10 bullet)
Insert after the idempotency bullet:
```
- The drain is a WorkManager job triggered by connectivity change, by app resume and by a periodic interval, and it keeps draining after the app process is killed on Android 14; the `dataSync` foreground-service type stays off, because a periodic worker that claims and drains the queue satisfies the requirement (AD-10).
```

### 28. `tickets/epic-offline-sync/epic-offline-sync.md` — Done when (new AD-9 visibility bullet)
Insert after the conflict bullet ("A note edited on two devices produces a resolved outcome in which neither version is silently dropped, and the app tells the person which version won and that a conflict occurred."):
```
- The retained version is user-visible: the sync status surfaces a conflict count, and the note detail shows the retained version for review (AD-9).
```

### 29. `tickets/epic-offline-sync/epic-offline-sync.md` — Boundaries (amend the conflicts rule to AD-9's full wording)
Replace:
```
- Conflict resolution keeps both versions. Last-write-wins is a documented fallback for a case where a merge is impossible, never a silent drop.
```
with:
```
- Conflict resolution keeps both versions. The survivor is written to the live note and the other version is retained in the notes-owned `conflicts` table, carrying the note id, both versions, both timestamps and the resolution taken. Last-write-wins is a documented fallback for a case where a merge is impossible, never a silent drop, and a fallback is recorded in the `conflicts` table like any other resolution (AD-9).
```

### 30. `tickets/epic-offline-sync/epic-offline-sync.md` — Boundaries (amend the "creates neither" line to include the conflicts table)
Replace:
```
- This epic consumes the local outbox table and the remote note table; it creates neither. The schema belongs to the notes epic and the remote table and RLS belong to the cloud epic.
```
with:
```
- This epic consumes the local outbox table and the notes-owned `conflicts` table, and the remote note table; it creates none of them. The local schema belongs to the notes epic and the remote table and RLS belong to the cloud epic (AD-5).
```

### 31. `tickets/epic-ai-intelligence/epic-ai-intelligence.md` — Done when (new AD-8 bullet)
Insert after the "No proposal changes a note until the person approves it. Rejecting a proposal leaves the note exactly as it was." bullet:
```
- Approving a proposal converts it into an ordinary local write through the same repository path as any other write, enqueuing an outbox entry like any other; there is no second write path that bypasses the outbox (AD-8).
```

### 32. `tickets/epic-voice-capture/epic-voice-capture.md` — Notes (AD-12 wording)
Replace:
```
- Decision: 2026-11-27 — a confirmed transcript is saved through the same repository path as a typed note, so voice-captured notes are first-class notes, not a separate kind of thing.
```
with:
```
- Decision: 2026-11-27 — a confirmed transcript is written by the ordinary create-note use case, which enqueues an outbox entry like any other write, so voice-captured notes are first-class notes, not a separate kind of thing (AD-12).
```

### 33. `tickets/epic-voice-capture/epic-voice-capture.md` — Boundaries (AD-12 touch point + replace the copied AI rule)
Replace:
```
- Touch point: the note repository interface — owned by the notes epic, used here to save the confirmed transcript.
```
with:
```
- Touch point: the ordinary create-note use case — owned by the notes epic, used here to save the confirmed transcript (AD-12).
```
and replace:
```
- Must not change: a note's content is unchanged by any AI proposal until the person approves that proposal.
```
with:
```
- Must not change: nothing is saved from a raw transcription; only the confirmed, edited transcript becomes a note (AD-12).
```

### 34. `tickets/epic-voice-capture/epic-voice-capture.md` — Done when (new AD-7 logging bullet)
Replace:
```
- Transcript text is never written to a log.
```
with:
```
- Transcript text is never written to a log, and the recorded audio body is never logged either — on JSON routes and on multipart audio routes alike (AD-7, AD-17).
```

### 35. `tickets/epic-voice-capture/epic-voice-capture.md` — Notes (replace the stale speech-to-text open question)
Replace:
```
- Open question: which speech-to-text service backs voice capture — the brief requires speech-to-text but names no provider, and the answer changes the AI service layer's shape.
```
with:
```
- Open question: which speech-to-text provider sits behind the proxy adapter — the on-device `speech_to_text 7.5.0` recognition path in the spine's stack, or a hosted provider. The adapter shape behind the proxy is settled (AD-7, AD-24); the offline speech pack's presence on `R58T34N6ARH` must be verified on hardware (spine Open Questions).
```

### 36. `architecture-mindspace/architecture-mindspace.md` — Open Questions (add the AI assistant shape)
Insert as a new bullet in the spine's Open Questions section:
```
- Is the AI assistant a chat surface over the note collection or a set of per-note actions? The brief lists both capabilities and does not say which shape the assistant takes; R13 names an "AI assistant" entry on the home screen, so the shape is not merely cosmetic.
```

### 37. `architecture-mindspace/architecture-mindspace.md` — Deferred (add the delete-vs-edit policy)
Insert as a new row in the Deferred table:
```
| Delete-vs-edit conflict policy — how a remote tombstone interacts with a locally edited note | AD-4 defines the tombstone and AD-9 defines detection on `updated_at` and content difference, but neither composes them into a stated outcome | before the sync epic is refined |
```

### 38. `tickets/tickets.toml` — epic-offline-sync `needs` string (remove the unused proxy dependency)
Change:
```
  { epic = 3, needs = "the authenticated identity, the RLS-protected remote mirror and the server-side proxy host" },
```
to:
```
  { epic = 3, needs = "the authenticated identity and the RLS-protected remote mirror" },
```

### 39. `tickets/epic-offline-sync/epic-offline-sync.md` — Done when (add the remote-to-local pull that AD-11 requires)
Insert after the "A note edited offline on the device, with the network restored afterwards, is visible from a second signed-in device." bullet:
```
- On sign-in the client enumerates the user's remote notes by id and imports each under its original id, so a restore repopulates the same id space the device used before; the device never generates a competing id and the cloud stores the device id verbatim (AD-11).
```

### 40. `tickets/epic-app-foundation/epic-app-foundation.md` — Done when (route shell, for the epic-cloud-account `needs` string)
Insert after the home-screen bullet:
```
- The app routing shell exists — routes declared once and screens reached by name, never by hand-built strings (AD-6).
```
