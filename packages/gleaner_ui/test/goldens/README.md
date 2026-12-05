# Screen golden tests

These PNGs capture the 11 screens and sheets at 360 × 760 in dark and light themes, in Arabic and English. Only Windows output is valid. The tests use the default mixed font mode with bundled brand fonts and Windows Segoe UI fonts.

Run both commands from `packages/gleaner_ui` on Windows to regenerate and verify the baselines.

```powershell
flutter test --tags golden --preset goldens --update-goldens
flutter test --tags golden --preset goldens
```

Review the PNG diffs before committing. Plain `flutter test` skips the `golden` tag. The `goldens` preset enables the skipped tests because `--tags` only filters them.
