# Bundled third-party licences

Shown on the About screen. Update this folder whenever a bundled part changes.

| File | Part | Licence | Where it ships |
|---|---|---|---|
| `yt-dlp.txt` | yt-dlp | Unlicense | Android (inside youtubedl-android, updated at runtime) and Windows |
| `yt-dlp-third-party.txt` | Parts bundled in the yt-dlp release binaries (Python, OpenSSL, curl_cffi, certifi, mutagen and others) | see file; includes GPL-2.0-or-later (mutagen), LGPL and MPL-2.0 parts | Windows (`yt-dlp_win.zip`) |
| `youtubedl-android.txt` | youtubedl-android 0.18.1 | **GPL-3.0** | Android |
| `python-3.12.txt` | CPython 3.12.11 (bundled by youtubedl-android) | PSF-2.0 | Android |
| `quickjs-ng.txt` | QuickJS-ng v0.18.0 (`qjs.exe`) | MIT | Windows (Android's library bundles its own QuickJS) |
| `deno.txt` | Deno v2.9.8 (`deno.exe`) | MIT | Windows (`engine/deno-LICENSE.txt`) |

youtubedl-android also bundles native libraries from Termux packages (OpenSSL, libffi, zlib, sqlite and others). Their licences match the matching entries in `yt-dlp-third-party.txt`.
