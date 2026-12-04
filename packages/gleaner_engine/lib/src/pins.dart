// Pinned third-party binaries for the Windows build. The one file to edit
// when moving to a new release. Hashes come from the publisher:
// yt-dlp's SHA2-256SUMS and the runtime release asset digests.
// Used by tool/fetch_windows_bins.dart (CI bundling) and quickjs.dart (runtime check).

const ytDlpTag = '2026.11.23';
const ytDlpWinZipUrl = 'https://github.com/yt-dlp/yt-dlp/releases/download/$ytDlpTag/yt-dlp_win.zip';
const ytDlpWinZipSha256 = '824860984b96ca01de09f98f7bfd74ed7bbdce72a3340b51af8b9dc5ee037a5f';

const quickJsTag = 'v0.18.0';
const quickJsUrl = 'https://github.com/quickjs-ng/quickjs/releases/download/$quickJsTag/qjs-windows-x86_64.exe';
const quickJsSha256 = 'ff03398d74ea6e6bd3a8e58058f7003225abcac229d7d57775b7aaae812a49c7';

const denoTag = 'v2.9.8';
const denoWinZipUrl = 'https://github.com/denoland/deno/releases/download/$denoTag/deno-x86_64-pc-windows-msvc.zip';
const denoWinZipSha256 = 'cba84b26e0df5ae7f74fc66b86a95b866872a86292ebd84fa1e959927edd93bf';
// deno.exe inside that zip (computed 2026-12-04 from the verified zip), for
// the start-up check of the bundled copy.
const denoExeSha256 = '924397800533d3eb0ed0c889b20ad70e18b970d93acd8135bc043f425e528266';
