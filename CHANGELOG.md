# Changelog

All notable changes to Digital Gleaner are recorded here. The format follows Keep a Changelog.

## Unreleased

### Added

- Get public text from video links, including titles, descriptions, chapters, transcripts, comments and live chat when available.
- Browse channels and playlists, queue videos for collection, and find previously saved file paths in history.
- Share video links to Gleaner on Android or paste links in the app.
- Export collected text as JSON, Markdown or CSV, and copy text to the clipboard.
- Set comment limits, choose transcript languages, and opt in to SponsorBlock.
- Choose Arabic or English, light or dark theme, and the interface font style in Settings.
- Check the yt-dlp version and install updates from Settings. Failed smoke tests roll back the update.
- Get captions, comments and replies from TikTok videos. Missing comments are requested again, and any gap is shown as "X of Y".
- Add `produced_by` to packs: the tool and version that read each video.
- Download a Windows x64 release ZIP with bundled engine binaries or an ARM64 Android debug APK from CI.

### Changed

- Run the Android engine in its own process, so cancelling stops it at once even during a network wait.
- Call the engine the harvest tool everywhere in the interface. Tool names stay in diagnostics, licences and packs.
- Apply Digital Gleaner's branded controls across the app and add its icon and name to the Windows executable.
- Try YouTube text collection without JavaScript first. Retry with JavaScript when needed, using bundled Deno on Windows when available.
- Prepare export files in the background so the interface stays responsive.
- Show collected and total comment counts when the platform provides a total.
- Hold new queue jobs while the Android app is in the background and keep the screen awake while collecting text.

### Fixed

- Windows engine updates no longer roll back every time: the smoke test now starts the new version.
- Keep Arabic and English screens usable at large text sizes and improve keyboard and screen-reader support for branded controls.
- Start the Windows queue when the system has yet to report a window lifecycle state.
- Recover the engine after the app closes during text collection or an update.
- Use the platform's comment total to detect incomplete YouTube results that need a JavaScript retry.
- Wait for an explicit update check before fetching a missing QuickJS runtime on Windows.
