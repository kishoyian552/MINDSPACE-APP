---
tracker_id: ""
id: ""
type: epic
title: "Voice capture"
parent: initiative-mindspace
covers: ["R6", "R7"]
sources:
  - _bmad-output/initiative-mindspace/product-brief.md
  - CLAUDE.md
companions:
  - _bmad-output/initiative-mindspace/architecture-mindspace/architecture-mindspace.md
after: [epic-app-foundation, epic-notes, epic-cloud-account, epic-offline-sync]
assignee: ""
refined: false
hitl: false
risk: medium
---

# Voice capture

## Description

A person speaks a thought, receives a speech-to-text transcript they can edit, and only then saves it as a note through the same repository path as a typed note, with microphone permission requested explicitly and its absence explained.

## Outcome

A person whose hands are busy can still get a thought into Mindspace, and what lands is their edited words rather than a raw recording.

## Done when

- Tapping Voice capture asks for microphone permission the first time, with a rationale stated before the system prompt appears.
- With permission granted, recording captures the person's voice and produces a transcript.
- The transcript appears in an editable field. A person can change it, and the corrected text is what gets saved.
- Saving writes a real note through the same repository path as a typed note, so it carries the same fields, syncs the same way and is searchable the same way.
- With permission denied, the screen explains why the microphone is needed and offers to open the app's settings; with permission permanently denied the app still says plainly what happened rather than failing silently.
- Transcript text is never written to a log, and the recorded audio body is never logged either - on JSON routes and on multipart audio routes alike (AD-7, AD-17).
- A real spoken thought on the physical phone becomes a real, editable, saved note.

## Boundaries

- This epic owns the speech-to-text provider adapter inside the server-side proxy; the proxy host itself is owned by the cloud epic.
- Recording and transcription happen only while the person is recording. Audio is not retained after the transcript is produced, unless the person explicitly asks to keep a recording.
- The transcript is editable and confirmed before it is saved. Nothing is saved straight from a raw transcription.
- The `RECORD_AUDIO` permission is added to the manifest here and nowhere else.
- This epic does not summarize or tag — the AI epic does that.
- Touch point: the ordinary create-note use case — owned by the notes epic, used here to save the confirmed transcript (AD-12).
- Touch point: the server-side speech proxy host — owned by the cloud epic, called here.
- Must not change: nothing is saved from a raw transcription; only the confirmed, edited transcript becomes a note (AD-12).
- Must not change: the build loop runs one build at a time with hot reload preferred over rebuilds; the Gradle JVM heap is `-Xmx2G -XX:MaxMetaspaceSize=1G` to match the 8 GB host, and no Docker, background server or parallel agent run is started (AD-24).

## References

- parent — `_bmad-output/initiative-mindspace/initiative-mindspace.md`, Requirements R6–R7
- architecture — `_bmad-output/initiative-mindspace/architecture-mindspace/architecture-mindspace.md`, AD-7, AD-12, AD-18, AD-19
- architecture — `_bmad-output/initiative-mindspace/architecture-mindspace/architecture-mindspace.md`, Consistency Conventions
- product brief — `_bmad-output/initiative-mindspace/product-brief.md`, section 5
- project constraints — `CLAUDE.md`, Android specifics
- project constraints — `CLAUDE.md`, Architecture

## Notes

- Decision: 2026-11-27 — a confirmed transcript is written by the ordinary create-note use case, which enqueues an outbox entry like any other write, so voice-captured notes are first-class notes, not a separate kind of thing (AD-12).
- Open question: which speech-to-text provider sits behind the proxy adapter — the on-device `speech_to_text 7.5.0` recognition path in the spine's stack, or a hosted provider. The adapter shape behind the proxy is settled (AD-7, AD-24); the offline speech pack's presence on `R58T34N6ARH` must be verified on hardware (spine Open Questions).
