# Bundled third-party licences

Shown on the About screen. Update this folder whenever a bundled part changes.

| File | Part | Licence | Where it ships |
|---|---|---|---|
| `yt-dlp.txt` | yt-dlp | Unlicense | Android and Windows, updated at runtime |
| `yt-dlp-third-party.txt` | Parts inside the yt-dlp release binaries (Python, OpenSSL, curl_cffi, certifi, mutagen and others) | see file; includes GPL-2.0-or-later (mutagen), LGPL and MPL-2.0 parts | Windows (`yt-dlp_win.zip`). Its texts also cover the packages listed below. |
| `yt-dlp-ejs.txt` | yt-dlp-ejs 0.8.0 | Unlicense; contains Meriyah (ISC) and Astring (MIT) | Android and Windows |
| `tiktok-scraper.txt` | tiktok-scraper, and its `signer.py` from Douyin_TikTok_Download_API | MIT, and Apache-2.0 for `signer.py` | Android and Windows |
| `chaquopy.txt` | Chaquopy 17.2.0 | MIT | Android |
| `python.txt` | CPython 3.13 (Android) and 3.14 (Windows reader) | PSF-2.0 | Android and Windows |
| `quickjs-ng.txt` | QuickJS-ng v0.18.0 | MIT | Android (`libqjs.so`) and Windows (`qjs.exe`) |
| `deno.txt` | Deno v2.9.8 (`deno.exe`) | MIT | Windows (`engine/deno-LICENSE.txt`) |

Python packages shipped beside yt-dlp, with their texts in `yt-dlp-third-party.txt`:

- Android and the Windows reader: curl_cffi (with curl-impersonate, curl, BoringSSL, nghttp2, ngtcp2, nghttp3, zstd, brotli and zlib inside), cffi, libffi, certifi.
- Android only: pycparser, requests, urllib3, idna, charset-normalizer, and Chaquopy's builds of OpenSSL and SQLite.
