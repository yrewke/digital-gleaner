# Digital Gleaner

[العربية](README.ar.md)

Digital Gleaner collects public text from video links on Windows and Android. Depending on what the site provides, it collects the title, description, chapters, transcripts with timestamps, comments with replies and like counts, and live chat. Export the results as JSON, Markdown or CSV.

Gleaner displays thumbnails without saving them. It never downloads video or audio.

## Install on Windows

1. Open a successful CI run in GitHub Actions and download the `digital-gleaner-windows-x64` artifact.
2. Extract `digital-gleaner-<version>-windows-x64.zip`.
3. Open the `Release` folder and run `digital_gleaner.exe`. Keep the folder intact.

## Install on Android

1. In a successful CI run, download the `digital-gleaner-android-arm64-debug` artifact and extract it.
2. Open `app-arm64-v8a-debug.apk` on an ARM64 Android device. If Android asks, allow the app opening the APK to install unknown apps. Then confirm the installation.

F-Droid availability is planned for later.

## Privacy

Gleaner has no account or tracking. The text it collects and its history stay on your device. For regular use, Gleaner contacts the video site and its content hosts for text and thumbnails. When you check for a yt-dlp update in Settings, Gleaner also contacts GitHub for the check and any update files.

Options that contact another service ask for permission before you first enable them. SponsorBlock, for example, is off by default. If you enable it, the service receives the first 4 characters of a hash of the video ID and can see your IP address.

## Supported sites

Gleaner uses yt-dlp for most sites and its own reader for TikTok videos. Site support depends on the installed version. Tests on Windows covered YouTube text, and TikTok details, captions and comments. Available text varies by site and video. See the [engine test report](spikes/engine/REPORT.md).

## Licence

Digital Gleaner is free software under the GNU General Public License, version 3 or any later version. See [LICENSE](LICENSE) and [NOTICE](NOTICE).

## Build from source

Install Flutter 3.50.0, the version pinned in [CI](.github/workflows/ci.yml), and set up the Flutter toolchain for your target platform.

For Windows, run these commands from the repository root in PowerShell to fetch the engine binaries and build the app.

```powershell
Set-Location packages/gleaner_engine
flutter pub get
dart run tool/fetch_windows_bins.dart ../../app/windows/engine
Set-Location ../../app
flutter build windows --release
```

For Android, install Android SDK Platform 37. Run these commands from the repository root to build the same ARM64 debug APK as CI.

```sh
cd app
flutter build apk --debug --target-platform android-arm64 --split-per-abi
```

See [CONTRIBUTING.md](CONTRIBUTING.md) for local checks.
