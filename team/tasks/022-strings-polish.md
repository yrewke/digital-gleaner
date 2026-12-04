Status: ready

# Task 022: Arabic and English string polish

Read `TEAM.md` first. Testing mode applies: run `flutter analyze` and `flutter test` only in the projects you change, one job at a time. Do not run local Windows or Android builds, and never start the emulator. Report in English.

## Do

1. Read every entry in `packages/gleaner_ui/lib/src/strings.dart` (`GStrings`, Arabic and English).
2. **English:** short, plain, active voice, sentence case, and the same word for the same thing everywhere (reap, video, collection, queue, export). No exclamation marks.
3. **Arabic:** natural modern standard Arabic, not translated word for word. Avoid "تم" and "قام بـ" constructions. Use Arabic punctuation (، ؛ ؟) and Western digits. Use one term per concept, matching the English list (حصاد for reap, and so on; keep the terms the file already uses most).
4. **Error messages:** every `ErrorCode` from `gleaner_core` and every `WarningCode` has a message that says what happened and what the user can do next (for example "try again in N minutes", "sign-in videos are not supported"). Add any that are missing.
5. Keep every key. Do not rename keys. The two languages must have the same key set.

## Tests

Keep or add a test that both languages have the same keys, that no value is empty, that placeholders (`{n}` and similar) match between the two languages, and that no Arabic value holds Eastern Arabic digits.

## Rules for every task

- Leave every test you touch green. Fix the code, not the test intent, unless the test is wrong (say why in the report).
- Do not change `docs/DECISIONS-LOG.md`. List any decision in the report under "Decisions for the log"; the manager logs it.
- Do not change product scope: Gleaner is text only (no media download).
- Commit in small steps with clear messages. Do not push.
- Never commit secrets, personal data, local user paths or `*.log` files.
- The report lists files changed, tests run with counts, and anything skipped and why.
