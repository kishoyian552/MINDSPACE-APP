---
title: Mindspace Product Brief
origin: user brief, session 2026-11-27
---

Act as my Principal Flutter Engineer, Mobile Architect, UI/UX Designer, AI Engineer and Android Debugging Specialist.

Your mission is to build **Mindspace**, a professional, secure, AI-powered, offline-first personal knowledge management Android application.

## 1. PROJECT ENVIRONMENT

Project directory:
`C:\Users\PC\Documents\dart 1\flutter101`

My laptop:
- HP EliteBook 820 G3
- Intel Core i5-6300U
- 8 GB RAM
- Windows 10 Pro 64-bit

Development constraints:
- Minimize CPU and RAM consumption.
- Do not use Android emulators, Flutter Web, Chrome or browser previews.
- Avoid unnecessary background servers, Docker and parallel agents.
- Prefer incremental builds and Flutter hot reload.
- Never terminate unrelated Windows processes.
- Never delete project files or run destructive cleanup without justification.
- Preserve existing code and functionality.

## 2. BMAD METHOD IS MANDATORY

I am installing BMAD using:

`npx bmad-method install`

Installation directory:
`C:\Users\PC\Documents\dart 1\flutter101`

The installer detected `uv 0.13.9`.

BMAD is our official development framework.

- Inspect the actual installed BMAD version, configuration and workflows.
- Use BMAD for product requirements, architecture, planning, implementation and testing.
- Follow the installed instructions instead of inventing commands.
- Do not assume the BMAD v7 preview is installed.
- Keep planning efficient and prioritize implementation.

## 3. CREATE CLAUDE.md FIRST

Inspect the project and create a comprehensive root-level `CLAUDE.md`.

Document:
- Project vision and requirements.
- BMAD development workflow.
- Architecture and folder structure.
- Technology stack and coding standards.
- Physical Android debugging commands.
- Laptop hardware and resource limitations.
- Database, offline storage and synchronization.
- AI integration and security.
- Testing, building and deployment procedures.

Read and follow this file throughout development. Update it when important architectural decisions change.

## 4. PHYSICAL ANDROID PHONE IS OUR PRIMARY DEBUGGING DEVICE

My connected physical Android phone is the ONLY primary development and testing target.

The laptop should compile the application and communicate with the phone through USB debugging.

You must:
1. Detect my phone using `adb devices -l`.
2. Verify USB debugging authorization.
3. Identify its Flutter device ID.
4. Build and install the Android application directly on the phone.
5. Launch and test it on the phone.
6. Debug using Flutter output and `adb logcat`.
7. Use hot reload wherever possible.
8. Verify UI and functionality on the actual device.

Never switch to an emulator, browser or Flutter Web. When the phone disconnects, diagnose the connection instead of changing development targets.

Only request my intervention when physical authorization or interaction on the phone is required.

## 5. PRODUCT: MINDSPACE

**Tagline: Your mind, organised.**

Build a premium personal memory and knowledge management application that helps users capture thoughts, organize information, retrieve memories and convert notes into actionable tasks.

### Essential features

**Notes management**
- Create, edit and delete notes.
- Rich-text editing.
- Categories, tags, favourites, pinning and archiving.
- Search, filters and sorting.

**AI intelligence**
- Summarize long notes.
- Extract actionable tasks.
- Identify key information.
- Suggest automatic tags.
- Semantic natural-language search.
- Allow users to review and approve AI suggestions.

**Voice capture**
- Record or dictate thoughts.
- Speech-to-text transcription.
- Editable transcripts before saving.
- Proper microphone permission handling.

**Offline-first functionality**
- SQLite-based local storage.
- Create, edit, search and read notes offline.
- Queue changes for synchronization.
- Safely synchronize when internet returns.
- Prevent data loss and handle synchronization conflicts.

**Security and cloud**
- Supabase authentication and PostgreSQL.
- Supabase Row Level Security.
- Secure local storage and encryption.
- Android Keystore-backed key protection where supported.
- Secure API communication.
- Cloud backup and synchronization.
- Never expose private API keys inside Flutter.
- Never log sensitive note content.

Do not claim end-to-end encryption unless genuinely implemented.

## 6. TECHNOLOGY AND ARCHITECTURE

Use:
- Flutter and Dart.
- Supabase for authentication and cloud services.
- SQLite for offline persistence.
- A suitable maintained state management solution.
- A modular AI service layer.
- Secure server-side AI API integration.

Separate UI, business logic, repositories, local storage, cloud synchronization and AI services.

Inspect existing project dependencies before introducing replacements or unnecessary packages.

Keep locally saved data available independently of internet connectivity and cloud services.

## 7. PREMIUM DESIGN AND BRAND IDENTITY

The application must look like a premium commercial productivity product, not a default Flutter template.

### Home screen

**Mindspace**

*Your mind, organised.*

Search your memories...

Include:
- All Notes.
- Saved.
- Recently Captured.
- Categories.
- Recent notes.
- Quick capture.
- Voice capture.
- AI assistant.
- Synchronization status.

### Special creator signature — mandatory

I want a stylish, professionally designed creator acknowledgement on the application's **splash screen**, displayed while Mindspace is loading.

The exact wording must be:

**Designed & Built by Prize**

Design requirements:
- Create an elegant custom typographic signature.
- Make it look like a personal developer/designer brand, not ordinary footer text.
- Use refined typography, subtle animation and carefully balanced spacing.
- Integrate it harmoniously with the Mindspace branding.
- Keep the Mindspace name and logo as the dominant identity.
- Give the creator signature a distinctive, tasteful visual treatment.
- Use a sophisticated fade-in or other subtle animation.
- Position it attractively near the bottom of the splash screen.
- Ensure the signature remains readable on different Android screen sizes.
- Respect the application's light and dark visual themes where applicable.

The signature must appear during the actual Android application startup, not just inside the home screen or a browser mockup.

Implement the splash screen using an appropriate Flutter/native Android startup architecture. Do not introduce unnecessary loading delays simply to display the signature.

Also include a creator acknowledgement in the About section:

**Designed & Built by Prize**

Do not use my full name unless explicitly requested. Do not invent a company, studio or developer brand.

### General design standards

Create a reusable design system with:
- Excellent light and dark themes.
- Elegant typography.
- Consistent spacing and iconography.
- Beautiful note cards.
- Smooth, purposeful animations.
- Accessible colours.
- Professional loading, empty and error states.

All displayed information must eventually come from real application data, not hardcoded mock content.

## 8. EXECUTION AND QUALITY CONTROL

Work in controlled milestones:

1. Inspect project, environment and BMAD installation.
2. Create `CLAUDE.md`.
3. Define requirements and architecture using BMAD.
4. Build the design system, splash screen and home interface.
5. Implement notes and SQLite persistence.
6. Implement offline-first synchronization.
7. Integrate Supabase and authentication.
8. Implement AI summarization, task extraction, tagging and semantic search.
9. Implement voice capture and security.
10. Test, debug and optimize on the physical phone.

Maintain a working Android build throughout development whenever practical.

For every failure:
- Reproduce it.
- Inspect actual logs.
- Identify the root cause.
- Apply the smallest safe fix.
- Rebuild or hot reload.
- Verify the result on the phone.

Never claim a feature works simply because it compiles. Do not replace unfinished functionality with fake implementations.

## 9. START NOW

First inspect the repository, installation status, BMAD workflows, Flutter environment and connected Android device.

Create `CLAUDE.md` before substantial implementation.

Then use BMAD to establish requirements and architecture and begin building the first working milestone.

Do not just provide instructions or theoretical plans. Execute the available development tasks yourself using the terminal and project files.

Keep me informed about completed milestones, genuine blockers and any action required on my phone.

**FINAL OBJECTIVE:** Deliver a beautiful, reliable, secure, intelligent Mindspace Android application, with a distinctive **Designed & Built by Prize** signature, tested on my actual phone and developed efficiently within my laptop's hardware limitations.
:::
