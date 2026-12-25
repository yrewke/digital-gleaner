# F-Droid checklist

For Ahmed. Nothing has been submitted. Check each item against the current [F-Droid inclusion policy](https://f-droid.org/docs/Inclusion_Policy/) before applying.

## What is ready

- Store text, version code 1 changelog and 512x512 icon in `fastlane/metadata/android/` (`en-US`, `ar`). No screenshots yet.
- Licence: GPL-3.0-or-later (`LICENSE`, `NOTICE`).
- No telemetry, analytics, crash upload or accounts.

## Reproducible build

- [ ] Pin the toolchain in the build recipe: Flutter 3.50.0 (see `.github/workflows/ci.yml`), JDK 17 target, Android SDK Platform 37.
- [ ] Commit every `pubspec.lock` used by the build, and build from a version tag.
- [ ] Build command: `cd app` then `flutter build apk --release --target-platform android-arm64 --split-per-abi`. No release build has been verified.
- [ ] Release signing currently uses the debug key (`app/android/app/build.gradle.kts`). Remove it or add real signing. F-Droid signs its own builds unless reproducible builds with your signature are set up.
- [ ] With `--split-per-abi`, Flutter offsets the version code per ABI (arm64 becomes 2001, not 1). Decide the version code scheme, then name the changelog file to match.
- [ ] Confirm the application ID `com.irewak.digital_gleaner` (still marked TODO in Gradle) and the app label (`digital_gleaner` in the manifest). The ID cannot change after publication.

## yt-dlp and Python through Chaquopy

- [ ] The Chaquopy Gradle plugin 17.2.0 (MIT) comes from Maven Central and downloads a prebuilt CPython 3.13 for Android. The Python packages come from PyPI and Chaquopy's package index; curl_cffi, cffi and libffi are prebuilt native code. QuickJS-ng is built from source.
- [ ] F-Droid expects binaries to be built from source or to come from sources it trusts. Ask the F-Droid reviewers whether these are accepted, or what must be built from source. This is the largest risk.
- [ ] The app can update yt-dlp at runtime from GitHub releases, only when the user checks for an update. Downloading executable code is something F-Droid reviews closely. Be ready to explain it, or to disable it in an F-Droid build flavour.

## Licences

- [ ] Licence texts for bundled parts are in `packages/gleaner_engine/licenses/` and shown on the About screen.
- [ ] Font licences are in `packages/gleaner_ui/assets/fonts/licenses/`. Check that each bundled font allows redistribution.

## Dependencies

- [ ] No Google Play services, Firebase or other proprietary SDK is intended. Verify the resolved release dependency tree and run the F-Droid scanner on the APK.

## Likely anti-features

- `NonFreeNet`: the app exists to read YouTube and other non-free network services.
- Mention SponsorBlock (optional, off by default) and the GitHub update check in the submission notes.

## Before submitting

- [ ] Add screenshots.
- [ ] Add the `images/` and text files for any other locale you want.
- [ ] Run `fdroid lint` and `fdroid build` with the recipe.
