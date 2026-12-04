Status: ready

# Task 020: export edge-case tests

Read `TEAM.md` first. Testing mode applies: run `flutter analyze` and `flutter test` only in the projects you change, one job at a time. Do not run local Windows or Android builds, and never start the emulator. Report in English.

## Do

Add tests in `packages/gleaner_core/test/exporters_test.dart` (or a new `exporters_edge_test.dart`) for JSON, Markdown and CSV exports:
1. A huge comment tree: 5,000 top comments with replies, 3 levels deep. Exports finish, the reply order and nesting are right, and CSV has one row per comment with the right parent id.
2. An empty transcript (track with zero cues), no transcripts at all, no comments, no chapters, no description.
3. RTL and mixed text: Arabic comments, Arabic plus English plus emoji, and right-to-left marks. The text comes out byte-for-byte unchanged in all three formats.
4. CSV quoting: commas, double quotes, newlines (`\n` and `\r\n`), leading `=`, `+`, `-` and `@` (formula injection: check the current behaviour against `docs/CONTRACTS.md`; if the contract says nothing, list it as a decision for the log and do not change the output), a leading BOM, and tabs.
5. Markdown escaping: titles and comments holding `#`, `*`, `_`, `` ` ``, `|` and `[]()` do not break the document structure.
6. JSON: `_note_for_ai` stays the first key, and the output is valid UTF-8 JSON that parses back to the same values.

If a test exposes a real bug, fix it in `exporters.dart` with the smallest change and say so in the report.

## Rules for every task

- Leave every test you touch green. Fix the code, not the test intent, unless the test is wrong (say why in the report).
- Do not change `docs/DECISIONS-LOG.md`. List any decision in the report under "Decisions for the log"; the manager logs it.
- Do not change product scope: Gleaner is text only (no media download).
- Commit in small steps with clear messages. Do not push.
- Never commit secrets, personal data, local user paths or `*.log` files.
- The report lists files changed, tests run with counts, and anything skipped and why.
