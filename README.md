# Digital Gleaner

Digital Gleaner (Arabic: الحاصد الرقمي) is a text-only app for Android and Windows. The user pastes or shares a video link, or a channel, playlist or search, and gets the public text: title, description, transcripts with timestamps, comments with likes and replies, chapters and live chat. It exports JSON, Markdown, CSV or clipboard. It never downloads or saves video, audio or images. Thumbnails are only displayed. It must later merge into Digital Shadow as a module.

## Layout

- `packages/gleaner_core/` contains pure Dart models and text processing.
- `packages/gleaner_engine/` contains the Android and Windows Flutter plugin.
- `packages/gleaner_ui/` contains the Flutter widgets and screens.
- `app/` is the Flutter app shell and depends on all three packages.
- `design/` holds the screen design reference.
- `team/` holds the task board, tasks and runner.
- `.github/workflows/ci.yml` runs checks and uploads debug builds.

## Test and analyze

Install Flutter 3.50.0 and put `flutter` on your PATH. From the repository root, run this in PowerShell.

```powershell
foreach ($project in 'packages/gleaner_core', 'packages/gleaner_engine', 'packages/gleaner_ui', 'app') {
    Push-Location $project
    try {
        flutter test
        if ($LASTEXITCODE -ne 0) { throw "Tests failed in $project" }
        flutter analyze --no-pub
        if ($LASTEXITCODE -ne 0) { throw "Analysis failed in $project" }
    } finally {
        Pop-Location
    }
}
```

The tests run without a phone or emulator.
