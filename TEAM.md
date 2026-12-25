# Digital Gleaner build team

Started 2026-12-03 on the owner's instruction (Ahmed Modwi). This is the team charter. Every agent reads it before working.

## Product in one paragraph

Digital Gleaner (Arabic: الحاصد الرقمي) is a text-only app for Android and Windows. The user pastes or shares a video link, or a channel, playlist or search, and gets the public text: title, description, transcripts with timestamps, comments with likes and replies, chapters and live chat. It exports JSON, Markdown, CSV or clipboard. It never downloads or saves video, audio or images. Thumbnails are only displayed. It must later merge into Digital Shadow as a module.

Read these before writing code:
- Product, screens and UI rules: `E:\Digital Shadow\VI\skills\digital-shadow-brand\library\GLEANER.md`
- Brand rules (colours, fonts, icons): `E:\Digital Shadow\VI\skills\digital-shadow-brand\SKILL.md`
- Screen design to match: `design/index.html` in this repo (serve the `design/` folder over HTTP to view it)

## Hard rules

1. **Flutter only.** One codebase for Android and Windows.
2. **One engine, several readers inside it; all updatable without GUI changes.** yt-dlp is the main reader, and a TikTok reader handles TikTok videos (D-039). The user must never notice separate tools. The UI never sees a reader's name, flags or raw output. Only `gleaner_engine` talks to the readers, and the engine maps typed Dart requests to flags and parses yt-dlp JSON (`-J`, `info.json`). yt-dlp is updated at runtime from its official release, checked against `SHA2-256SUMS`. Keep the last working version and roll back if a smoke test fails.
3. **Advanced options are a data registry.** One list entry per option (id, label keys, yt-dlp flag mapping, type). The UI renders from the list. A new yt-dlp option means one new entry.
4. **Privacy.** No telemetry, analytics or crash upload. Network only to the source platform, plus SponsorBlock when the user turns it on (off by default). No accounts or cookies by default.
5. **Text only.** No video, audio or image download, and no FFmpeg.
6. **Tests come with code.** No merge without tests. The manager writes contract and integration tests. Pure Dart code must be testable without a phone.
7. **Own your folders.** Edit only the paths your task names. Ask the manager before touching anything else.
8. **English** in code, comments, commits, task files and reports.

## Testing mode (owner order, 2026-12-04)

Code writing is done. Build and test now. The manager runs builds and tests, finds failures, and fixes them directly or writes Codex fix tasks. Run heavy work one job at a time, because the laptop is weak (2 cores, 8 GB RAM): no parallel Gradle and Flutter builds, and never the emulator. Phone tests need Ahmed for wireless ADB pairing; ask him through the main session when you are ready. Prefer GitHub Actions for builds once the repo has a remote (pending Ahmed's approval).

## Repository layout (target)

```
packages/gleaner_core/     pure Dart: models, VTT parser, comment tree, pack builder, JSON/MD/CSV exporters, foreground queue, option registry
packages/gleaner_engine/   one Dart interface; adapters: android (platform channel to Python in its own process), desktop (yt-dlp binary and the reader's Python via Process); updater
packages/gleaner_cli/      gleaner.exe: command line and MCP server, pure Dart, on gleaner_engine's desktop part
packages/gleaner_ui/       brand kit (tokens, fonts, pixel basket, components) and all screens
app/                       thin Flutter app shell: wiring, share intent, navigation
design/                    HTML screen design (reference only)
team/                      task files, reports, Codex runner
.github/workflows/         CI for Android and Windows
```

`app/` depends on the three packages. Digital Shadow will later depend on the same packages.

## Roles

| Agent | Model | Owns |
|---|---|---|
| Manager (team lead) | Claude Opus | Contracts and public APIs, tests, reviews, merges, the task board, writing Codex tasks, unblocking anyone |
| Engine engineer | Claude Opus | `packages/gleaner_engine/`: Android bridge, desktop runner, updater with rollback, YouTube JS runtime and PO token handling |
| Codex worker | Codex `gpt-6.2-sol` | Every other coding task (core, brand kit, screens, CI), one task at a time, in order |

## How we talk

- **Task board:** `team/BOARD.md`. The manager keeps it current: every task, owner, status, and a short log line for each event.
- **Codex tasks:** one file per task in `team/tasks/NNN-short-name.md`. The manager sends each task to Codex through Digital Space Codeg (owner rule 2026-12-05), using a team config and Codex thread kept for Gleaner only, outside this repo. Never `codex exec`. Codex writes its report to `team/reports/NNN.md`. The manager reviews each report before writing the next dependent task.
- **Claude agents:** message each other directly. The manager is the hub: the engine engineer sends API questions and finished milestones to the manager.
- **Owner:** the manager reports progress to Ahmed through the main session. Decisions outside this charter go to Ahmed.

## Phases

0. Manager writes contracts (`docs/CONTRACTS.md`, Dart interfaces, data model) while the engine engineer runs the spike: prove yt-dlp runs from Flutter on the TECNO Android 12 phone and on Windows, including a YouTube transcript and comments. If the spike fails, stop and report before more work starts.
1. Codex: skeleton and CI, then brand kit, then core. Engine engineer builds the engine.
2. Codex: screens, in the order the manager sets.
3. Integration and testing on the phone (one device, serial).

## Environment

- Weak laptop (2 cores, 8 GB RAM). Never start the Android emulator.
- Flutter at `C:\dev\flutter`. Android tools need `JAVA_HOME=C:\Program Files\Android\Android Studio\jbr`.
- Phone: TECNO CAMON 19 Neo, Android 12, arm64, reached by wireless ADB only (the USB port is broken). HiOS kills background apps aggressively.
- Heavy builds can run in GitHub Actions instead of the laptop.
