// Pinned third-party binaries for the Windows build. The one file to edit
// when moving to a new release. Hashes come from the publisher:
// yt-dlp's SHA2-256SUMS, QuickJS-ng's GitHub asset digest.
// Used by tool/fetch_windows_bins.dart (CI bundling) and quickjs.dart (runtime check).

const ytDlpTag = '2026.11.23';
const ytDlpWinZipUrl = 'https://github.com/yt-dlp/yt-dlp/releases/download/$ytDlpTag/yt-dlp_win.zip';
const ytDlpWinZipSha256 = '824860984b96ca01de09f98f7bfd74ed7bbdce72a3340b51af8b9dc5ee037a5f';

const quickJsTag = 'v0.18.0';
const quickJsUrl = 'https://github.com/quickjs-ng/quickjs/releases/download/$quickJsTag/qjs-windows-x86_64.exe';
const quickJsSha256 = 'ff03398d74ea6e6bd3a8e58058f7003225abcac229d7d57775b7aaae812a49c7';
