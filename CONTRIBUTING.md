# Contributing

Use Flutter 3.50.0 as pinned in [CI](.github/workflows/ci.yml). See the [README](README.md) for the source build commands.

## Repository layout

- `packages/gleaner_core` contains Dart models, text parsers, exports, settings, history and the queue.
- `packages/gleaner_engine` wraps yt-dlp and the TikTok reader on Android and Windows and manages engine updates.
- `packages/gleaner_ui` contains the brand components and Flutter screens.
- `app` wires the packages together and handles platform integration.

## Local checks

From the repository root, run this PowerShell loop. It runs tests and analysis in each project in turn. The tests do not require a phone or emulator.

```powershell
foreach ($project in 'packages/gleaner_core', 'packages/gleaner_engine', 'packages/gleaner_ui', 'app') {
    Push-Location $project
    try {
        flutter test
        if ($LASTEXITCODE -ne 0) { throw "Tests failed in $project" }
        flutter analyze --no-pub --no-fatal-infos
        if ($LASTEXITCODE -ne 0) { throw "Analysis failed in $project" }
    } finally {
        Pop-Location
    }
}
```

To check one package, enter its directory and run the same two Flutter commands there.

## Commits

Keep commits small and write short, imperative subjects in English. Follow the prefixes in the Git history, such as `feat(ui): add …`, `fix(engine): handle …`, `docs: describe …` and `ci: package …`.

## Licence

Contributions are licensed under the same terms as Digital Gleaner, GPL-3.0-or-later. See [LICENSE](LICENSE) and [NOTICE](NOTICE).
