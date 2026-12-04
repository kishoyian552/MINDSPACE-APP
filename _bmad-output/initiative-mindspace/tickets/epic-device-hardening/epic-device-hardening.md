---
tracker_id: ""
id: ""
type: epic
title: "Device hardening and release readiness"
parent: initiative-mindspace
covers: ["R18"]
sources:
  - _bmad-output/initiative-mindspace/product-brief.md
  - CLAUDE.md
companions:
  - _bmad-output/initiative-mindspace/architecture-mindspace/architecture-mindspace.md
after: [epic-app-foundation, epic-notes, epic-cloud-account, epic-offline-sync, epic-ai-intelligence, epic-voice-capture]
assignee: ""
refined: false
hitl: false
risk: medium
---

# Device hardening and release readiness

## Description

The app runs correctly on the physical phone under real use — tested, debugged, optimised for the target hardware, and signed for release without the debug key that the foundation epic sets in place.

## Outcome

The person who installs Mindspace from a store gets an app that starts fast, does not crash, and has every feature it claims — with each claim checked on real hardware rather than inferred from a passing build.

## Done when

- Every feature the app claims is exercised on the physical phone in a release build, and each one is confirmed working there before it is called done.
- The app holds a 60 fps frame budget on `R58T34N6ARH` in a release build for the note list, the note editor and the home screen, measured over a 30-second scroll, with no frame exceeding 32 ms. Any crash during the tracer walk fails the gate (AD-25).
- `android/app/build.gradle.kts` declares no custom `abiFilters` — neither in `defaultConfig` nor in `buildTypes`/`productFlavors` — so the app keeps Flutter's default `armeabi-v7a`, `arm64-v8a` and `x86_64` set and installs and runs on the 32-bit device (AD-20).
- No feature ships behind a feature flag; a feature is either in the build and working, or absent from the UI entirely (AD-22).
- The merged manifest is audited: `android:exported="false"` on every component that is not a launcher entry, `android:allowBackup="false"` on `<application>`, and the permissions the merged manifest actually carries (including those contributed by `workmanager_android`) are exactly the ones the built features need (AD-19).
- The app is signed with a real release key, not the debug key, and the debug keystore is not part of the release.
- The release build is obfuscated with split debug info kept outside version control, so a crash report can still be symbolicated.
- `dart analyze --fatal-infos` is clean and `flutter test` passes, on the day the release is cut.
- The full tracer path — capture a thought by voice or keyboard → store it locally → see it on the home screen → find it by keyword and by meaning → let AI propose a summary, a task and tags → approve some of them → sync it to the cloud — is walked end to end on the phone.
- Any feature not actually working on the phone is recorded as unfinished rather than presented as done.

## Boundaries

- This epic tests, debugs, optimises and signs. It does not add features; a missing feature is a gap in an earlier epic, and this epic reports it rather than building it around.
- The debug signing config set by the foundation epic is replaced here, not worked around.
- Optimisation targets the actual device — a Samsung SM-A135F on Android 14 with 32-bit arm — not a desktop or emulator profile.
- The release signing key and the debug symbol files are never committed.
- Touch point: the Android Gradle signing configuration — owned by the foundation epic, replaced here.
- Touch point: every sibling epic's on-device behaviour — owned by those epics, verified here.
- Must not change: a feature is only called done once it has been verified running on the physical phone.
- Must not change: the build loop runs one build at a time with hot reload preferred over rebuilds; the Gradle JVM heap is `-Xmx2G -XX:MaxMetaspaceSize=1G` to match the 8 GB host, and no Docker, background server or parallel agent run is started (AD-24).

## References

- parent — `_bmad-output/initiative-mindspace/initiative-mindspace.md`, Requirements R18
- architecture — `_bmad-output/initiative-mindspace/architecture-mindspace/architecture-mindspace.md`, AD-1, AD-19, AD-20, AD-22, AD-24, AD-25
- architecture — `_bmad-output/initiative-mindspace/architecture-mindspace/architecture-mindspace.md`, Consistency Conventions
- product brief — `_bmad-output/initiative-mindspace/product-brief.md`, section 8
- project constraints — `CLAUDE.md`, Environment
- project constraints — `CLAUDE.md`, Commands

## Notes

- Decision: 2026-11-27 — release builds are signed with a real key before distribution, since the current config signs release with the debug key.
- Open question: the release keystore does not exist yet — it must be generated, backed up and kept out of version control, which needs a decision about where it is stored.
