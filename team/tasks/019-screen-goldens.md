Status: ready

# Task 019: golden tests for every screen

Read `TEAM.md` first. Testing mode applies: run `flutter analyze` and `flutter test` only in the projects you change, one job at a time. Do not run local Windows or Android builds, and never start the emulator. Report in English.

## Do

1. Golden tests for every screen in `packages/gleaner_ui` (home, video, collection, queue, result, export sheet, settings, advanced, about, comment preset sheet, share sheet). Show each screen in 4 variants: dark+Arabic, dark+English, light+Arabic, light+English. Use fixed fake data (`FakeGleanerEngine`, `MemoryStore`) and a fixed clock, so output never changes between runs.
2. Load the real fonts (`DSLatin`, `DSArabicPixel`) in the test setup, so goldens show real glyphs and not boxes. Disable animations.
3. Tag the tests `golden` and add `packages/gleaner_ui/dart_test.yaml` so plain `flutter test` skips them (goldens differ by OS). Generate the files on this Windows machine with `flutter test --tags golden --update-goldens`, then run them again without `--update-goldens` to prove they pass. Commit the PNGs under `test/goldens/`.
4. Add a short `test/goldens/README.md`: how to update them, and that only Windows output is valid.

## Tests

`flutter test` (without tags) and `flutter test --tags golden` both pass in `packages/gleaner_ui`.

## Rules for every task

- Leave every test you touch green. Fix the code, not the test intent, unless the test is wrong (say why in the report).
- Do not change `docs/DECISIONS-LOG.md`. List any decision in the report under "Decisions for the log"; the manager logs it.
- Do not change product scope: Gleaner is text only (no media download).
- Commit in small steps with clear messages. Do not push.
- Never commit secrets, personal data, local user paths or `*.log` files.
- The report lists files changed, tests run with counts, and anything skipped and why.
