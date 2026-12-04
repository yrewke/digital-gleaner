Status: ready

# Task 023: F-Droid metadata (fastlane structure)

Read `TEAM.md` first. Testing mode applies: run `flutter analyze` and `flutter test` only in the projects you change, one job at a time. Do not run local Windows or Android builds, and never start the emulator. Report in English.

## Do

1. Create `fastlane/metadata/android/en-US/` and `fastlane/metadata/android/ar/`, each with `title.txt`, `short_description.txt` (at most 80 characters), `full_description.txt` (plain text or the small HTML subset F-Droid allows; text only, privacy and licence notes; claims must match README.md) and `changelogs/1.txt` for version code 1 (`app/pubspec.yaml` `version: 0.1.0+1`).
2. Add `images/icon.png` (512x512), generated from the same pixel-basket data as task 015's icon script (`app/tool/make_icon.dart`; reuse it, do not redraw). No screenshots yet.
3. Add `docs/FDROID.md`: what F-Droid needs from this repo (reproducible build notes, the yt-dlp and Python bundle via youtubedl-android, licences, no proprietary dependencies, anti-features if any, such as `NonFreeNet` because the app talks to YouTube). This is a checklist for Ahmed. Do not submit anything.

## Tests

A small test (in `app/test/`) checks that the files exist, the short descriptions are at most 80 characters, and `icon.png` is 512x512.

## Rules for every task

- Leave every test you touch green. Fix the code, not the test intent, unless the test is wrong (say why in the report).
- Do not change `docs/DECISIONS-LOG.md`. List any decision in the report under "Decisions for the log"; the manager logs it.
- Do not change product scope: Gleaner is text only (no media download).
- Commit in small steps with clear messages. Do not push.
- Never commit secrets, personal data, local user paths or `*.log` files.
- The report lists files changed, tests run with counts, and anything skipped and why.
