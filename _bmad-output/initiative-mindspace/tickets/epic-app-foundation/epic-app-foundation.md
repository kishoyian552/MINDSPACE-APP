---
tracker_id: ""
id: ""
type: epic
title: "App foundation and design system"
parent: initiative-mindspace
covers: ["R13", "R14", "R15", "R16", "R17"]
sources:
  - _bmad-output/initiative-mindspace/product-brief.md
  - CLAUDE.md
companions:
  - _bmad-output/initiative-mindspace/architecture-mindspace/architecture-mindspace.md
after: []
assignee: ""
refined: false
hitl: false
risk: medium
---

# App foundation and design system

## Description

A renamed Mindspace application installs on the physical phone, opens on a native splash carrying the creator signature, and renders a themed home screen built from a reusable design system of shared tokens, typography and route shell; it also owns the cross-cutting decisions every later epic builds on — the layer boundaries, the single state-management solution, the compile-time config surface and the logging policy.

## Outcome

A person installs Mindspace and opens it to a screen that already looks like the product the brief describes, and every later feature is built on the same tokens, layers and rules this epic settles.

## Done when

- `pubspec.yaml` declares `sdk: ^3.14.0` and the toolchain is upgraded to Flutter 3.50.1 / Dart 3.14.0 before the first package is added — `pubspec.yaml`, `CLAUDE.md` § Environment, `.metadata`, `android/settings.gradle.kts`, `android/gradle/wrapper/gradle-wrapper.properties` and the Java target in `android/app/build.gradle.kts` move in one change, with `sourceCompatibility` and `jvmTarget` at `JavaVersion.VERSION_17`; `flutter pub get` resolves and `dart analyze` is clean before the next package lands (AD-1).
- The app builds, installs and launches on device `R58T34N6ARH` under the Mindspace application id recorded in this epic's Notes as a Decision once chosen, not `com.example.flutter101`; `MainActivity.kt` and the namespace in `android/app/build.gradle.kts` move together.
- The launcher icon is a Mindspace icon, not the default Flutter icon.
- The Android manifest declares only the permissions the built features need, `android:exported="false"` on every non-launcher component, and `android:allowBackup="false"` on `<application>`; the merged manifest is what the permission audit reads (AD-19).
- The app routing shell exists — routes are declared once and screens are reached by name, never by hand-built strings (AD-6).
- The native Android launch theme shows the Mindspace identity with the exact text "Designed & Built by Prize" near the bottom, legible at any screen size, in both light and dark themes, during real startup and without an artificial delay.
- The night theme resolves to its own dark `launch_background` drawable, not the flat-white light one; `values/styles.xml` and `values-night/styles.xml` select the matching light and dark backgrounds (AD-14).
- The About section shows the exact text "Designed & Built by Prize".
- The home screen shows the Mindspace name, the tagline "Your mind, organised.", a search field reading "Search your memories...", and the entries All Notes, Saved, Recently Captured, Categories, Recent notes, Quick capture, Voice capture, AI assistant and Synchronization status.
- Light and dark themes, typography, spacing, iconography, note-card styling, animations and the loading, empty and error states exist as one reusable design system, not per-screen one-offs.
- Every foreground/background pair in both themes meets WCAG 2.2 AA contrast — 4.5:1 for body text and 3:1 for large text and meaningful graphics; interactive targets are at least 48×48 dp; every icon-only control carries a semantic label; and a theme validation test asserts the contrast ratios, so a token change that breaks one fails the suite (AD-23).
- Every value the home screen shows is read from real stored data; no placeholder content is hardcoded.
- The About section states plainly where a user's notes live and that the cloud service can read them; no string in `lib/` asserts end-to-end encryption of note content, in any language (AD-21).
- Placeholder data exists only in `test/` and `integration_test/`; a `lib/` type named other than a `Fake*` returns no fabricated content, and a repository returns either real stored data or a typed failure (AD-22).
- The layer boundaries, the state-management solution, the compile-time config surface and the logging policy are written down and every later epic waits on them.

## Boundaries

- This epic builds the scaffold, the design system and the shell. It does not build note storage, sync, cloud, AI or voice — those are sibling epics.
- The splash carries the Mindspace brand as the dominant identity; the creator signature sits near the bottom as a supporting credit, not a co-equal logo.
- The creator credit reads exactly "Designed & Built by Prize". No full name, no company or studio brand.
- No artificial delay is added to make the signature visible.
- Touch point: the Android host project — manifest, launch theme, resources, Gradle namespace; owner: this epic.
- Touch point: the shared design tokens and route shell — consumed by every later epic; owner: this epic.
- Must not change: the exact wording "Designed & Built by Prize" and "Your mind, organised."
- Must not change: the build loop runs one build at a time with hot reload preferred over rebuilds; the Gradle JVM heap is `-Xmx2G -XX:MaxMetaspaceSize=1G` to match the 8 GB host, and no Docker, background server or parallel agent run is started (AD-24).

## References

- parent — `_bmad-output/initiative-mindspace/initiative-mindspace.md`, Requirements R13–R17
- architecture — `_bmad-output/initiative-mindspace/architecture-mindspace/architecture-mindspace.md`, AD-1, AD-6, AD-13, AD-14, AD-15, AD-17, AD-18, AD-19, AD-20, AD-21, AD-22, AD-23, AD-25
- architecture — `_bmad-output/initiative-mindspace/architecture-mindspace/architecture-mindspace.md`, Consistency Conventions
- product brief — `_bmad-output/initiative-mindspace/product-brief.md`, section 7
- product brief — `_bmad-output/initiative-mindspace/product-brief.md`, section 1
- project constraints — `CLAUDE.md`, Environment
- project constraints — `CLAUDE.md`, Physical Android device

## Notes

- Decision: 2026-11-27 — this epic is the platform baseline and opens the build; the scaffold and design system are what every later epic stands on.
- Decision: 2026-11-27 — the application id is renamed to a Mindspace id before any release build; `MainActivity.kt` and the namespace in `android/app/build.gradle.kts` move together.
- Decision: 2026-11-27 — state management is BLoC/Cubit for the whole app, with no mixing of paradigms.
- Decision: 2026-11-27 — the compile-time config surface uses `--dart-define`, and no genuine secret is embedded in the Flutter application.
- Decision: 2026-11-27 — the logging policy never writes note content, auth tokens or transcript text to any log.
- Open question: the exact Mindspace application id and the launcher icon are not chosen yet; a `com.example` id and the default Flutter icon both contradict the premium product the brief describes.
