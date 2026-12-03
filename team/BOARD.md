# Task board

Owner of this file: the manager. Status values: `planned`, `ready`, `running`, `review`, `done`, `failed`, `blocked`.

| ID | Task | Owner | Depends on | Status |
|---|---|---|---|---|
| P0-A | Contracts: `docs/CONTRACTS.md`, Dart interfaces for core and engine, data model, option registry shape | Manager | none | review (draft v1 in `docs/`; moves to `packages/` after 001) |
| P0-B | Engine spike: yt-dlp from Flutter on the Android phone and on Windows (YouTube info, transcript, comments) | Engine engineer | none | planned |
| 001 | Repo skeleton: three packages and the app shell, analysis options, CI for Android and Windows | Codex | none | running |
| 002 | Brand kit in `gleaner_ui`: tokens, fonts, pixel basket and progress animation, base components | Codex | 001 | ready (queued after 001) |
| 003 | Core: models, VTT parser, comment tree, pack builder, exporters | Codex | 001, P0-A | planned (written after 001 review and contracts move) |
| T-1 | Contract tests for core models and pack format (written, run on 2026-12-04) | Manager | 001, P0-A | planned |

## Log

- 2026-12-03: Board created. Team charter in `TEAM.md`. Codex task 001 written as ready.
- 2026-12-03: Codex started task 001.
- 2026-12-03: Manager drafted `docs/CONTRACTS.md` and Dart interface drafts in `docs/contracts/` (P0-A, draft v1).
- 2026-12-03: Task 002 (brand kit) written as ready; runner takes it after 001. Tonight's mode: write code, no test or build runs.
