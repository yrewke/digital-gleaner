# Task board

Owner of this file: the manager. Status values: `planned`, `ready`, `running`, `review`, `done`, `failed`, `blocked`.

| ID | Task | Owner | Depends on | Status |
|---|---|---|---|---|
| P0-A | Contracts: `docs/CONTRACTS.md`, Dart interfaces for core and engine, data model, option registry shape | Manager | none | planned |
| P0-B | Engine spike: yt-dlp from Flutter on the Android phone and on Windows (YouTube info, transcript, comments) | Engine engineer | none | planned |
| 001 | Repo skeleton: three packages and the app shell, analysis options, CI for Android and Windows | Codex | none | ready |
| 002 | Brand kit in `gleaner_ui`: tokens, fonts, pixel basket and progress animation, base components | Codex | 001 | planned |
| 003 | Core: models, VTT parser, comment tree, pack builder, exporters | Codex | 001, P0-A | planned |

## Log

- 2026-12-03: Board created. Team charter in `TEAM.md`. Codex task 001 written as ready.
