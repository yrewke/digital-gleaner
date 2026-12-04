Status: ready

# Task 024: CI caching and speed

Read `TEAM.md` first. Testing mode applies: run `flutter analyze` and `flutter test` only in the projects you change, one job at a time. Do not run local Windows or Android builds, and never start the emulator. Report in English.

## Do

In `.github/workflows/ci.yml`:
1. Cache the pub cache (`~/.pub-cache`, or `%LOCALAPPDATA%\Pub\Cache` on Windows) keyed by every `pubspec.lock`, and the Gradle caches for the Android job keyed by the Gradle files. Keep the existing engine-binaries cache.
2. Turn on `cache: true` in `subosito/flutter-action` for the Flutter SDK.
3. Run analyze and tests once, not in both jobs. Put them in a separate `test` job on `ubuntu-latest`, and have the `android` and `windows` build jobs depend on it (`needs: test`). Keep the Windows-only engine fetch and the build verify steps in the `windows` job.
4. Add `concurrency` so a new push to `main` cancels the older run of the same workflow.
5. Keep every artifact name the same (`app-arm64-v8a-debug.apk`, and the Windows artifact from task 015).

You cannot run CI. Read the YAML carefully and keep it valid (check it with `python -c "import yaml,sys; yaml.safe_load(open(sys.argv[1]))" .github/workflows/ci.yml` if Python with PyYAML is present). The manager checks the first CI run.

## Rules for every task

- Leave every test you touch green. Fix the code, not the test intent, unless the test is wrong (say why in the report).
- Do not change `docs/DECISIONS-LOG.md`. List any decision in the report under "Decisions for the log"; the manager logs it.
- Do not change product scope: Gleaner is text only (no media download).
- Commit in small steps with clear messages. Do not push.
- Never commit secrets, personal data, local user paths or `*.log` files.
- The report lists files changed, tests run with counts, and anything skipped and why.
