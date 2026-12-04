---
tracker_id: ""
id: ""
type: epic
title: "AI intelligence"
parent: initiative-mindspace
covers: ["R4", "R5"]
sources:
  - _bmad-output/initiative-mindspace/product-brief.md
  - CLAUDE.md
companions:
  - _bmad-output/initiative-mindspace/architecture-mindspace/architecture-mindspace.md
after: [epic-app-foundation, epic-notes, epic-cloud-account, epic-offline-sync]
assignee: ""
refined: false
hitl: false
risk: high
---

# AI intelligence

## Description

The app summarizes a note, extracts its actionable tasks, identifies its key information, proposes tags and finds notes by meaning against the local index, with every AI result presented as a proposal the user approves or rejects.

## Outcome

A person with a thousand notes can ask a question in their own words and find the one they meant, and can hand a messy note to the app and get a usable summary, task list and tag set back — having the final say on every one.

## Done when

- Given a long note, the app returns a summary, the actionable tasks within it, its key information and a set of proposed tags — each as a distinct proposal the person can inspect.
- No proposal changes a note until the person approves it. Rejecting a proposal leaves the note exactly as it was.
- Approving a proposal converts it into an ordinary local write through the same repository path as any other write, enqueuing an outbox entry like any other; there is no second write path that bypasses the outbox (AD-8).
- An approved task proposal becomes a real task the person can see again later; an approved tag proposal becomes a real tag on the note.
- A person can ask a natural-language question and gets back the notes that match its meaning, not only notes containing the exact words.
- Semantic search queries the local index, so it answers from local data and does not wait on a network call for the note list.
- The AI service layer calls the server-side proxy; no provider SDK is embedded in the Flutter application and no provider key exists in the app.
- Note content sent to the proxy is never written to a log, and no proposal is applied without an approval.
- A real note on the physical phone returns real proposals that the person can approve and reject.

- An AI response is written to the local proposals store by the proxy client before it is shown, and the UI reads it back from the database rather than rendering the network response directly (AD-3).
- A proposal carries no persisted identity and no outbox entry. Approving it calls the notes epic's ordinary create-note or update-note use case and produces exactly one note write keyed on the note id; approving the same proposal twice performs no second write (AD-29).
- No proxy route returns an id the client persists as a domain identity — the proxy echoes only the client's own note id, byte-for-byte, and every id the client persists is a device-generated UUIDv7 (AD-30).

## Boundaries

- This epic owns the AI provider adapter inside the server-side proxy; the proxy host itself is owned by the cloud epic.
- Every AI result is a proposal. Nothing is applied silently, and no AI output is presented as the app's own judgment.
- Semantic search queries the local index, not the remote database.
- This epic does not record audio or transcribe — that is the voice epic.
- The app does not claim end-to-end encryption of note content; note text reaches the provider over encrypted transport only.
- Touch point: the semantic index table — owned by the notes epic, queried and written here.
- Touch point: the server-side AI proxy host — owned by the cloud epic, called here.
- Must not change: a note's content is unchanged by any AI proposal until the person approves that proposal.
- Must not change: the build loop runs one build at a time with hot reload preferred over rebuilds; the Gradle JVM heap is `-Xmx2G -XX:MaxMetaspaceSize=1G` to match the 8 GB host, and no Docker, background server or parallel agent run is started (AD-24).

## References

- parent — `_bmad-output/initiative-mindspace/initiative-mindspace.md`, Requirements R4–R5
- architecture — `_bmad-output/initiative-mindspace/architecture-mindspace/architecture-mindspace.md`, AD-3, AD-5, AD-7, AD-8, AD-15, AD-29, AD-30
- architecture — `_bmad-output/initiative-mindspace/architecture-mindspace/architecture-mindspace.md`, Consistency Conventions
- product brief — `_bmad-output/initiative-mindspace/product-brief.md`, section 5
- product brief — `_bmad-output/initiative-mindspace/product-brief.md`, section 6
- project constraints — `CLAUDE.md`, Architecture

## Notes

- Decision: 2026-11-27 — every AI result is a proposal the user reviews and approves; nothing is applied silently.
- Open question: is the AI assistant a chat surface over the note collection or a set of per-note actions — the brief lists both capabilities and does not say which shape the assistant takes.
- Open question: which AI provider sits behind the proxy, and whether semantic search uses that provider's embeddings or a local embedding model on the 32-bit arm device.
