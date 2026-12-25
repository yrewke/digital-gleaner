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

// The reader's own Python for Windows: python.org's embeddable package and
// three wheels from PyPI (hashes as published there). Same curl_cffi as in
// android/build.gradle.kts. python.org lists no SHA-256 for this file, so the
// Python hash was computed from the download on 2026-12-25.
const pythonTag = '3.14.11';
const pythonWinZipUrl = 'https://www.python.org/ftp/python/$pythonTag/python-$pythonTag-embed-amd64.zip';
const pythonWinZipSha256 = '52b9775fe08eb7344068fb2ea161482cd78fdccbbe921603271cd60aaaec5964';
const pythonWheels = [
  (
    'https://files.pythonhosted.org/packages/8f/b0/ace1d6fc05e822b854f9fb0a4a1ce5105f0bad1c19e34653f79bec096ea7/curl_cffi-0.17.1-cp310-abi3-win_amd64.whl',
    'ee47c4c8ae6a5e5893f99008648a6f1cc744ba5d8a42526395597775de589dd6',
  ),
  (
    'https://files.pythonhosted.org/packages/a7/06/1c3e01e3ba14c39f6d10bfbac52753b7e22259e38088e5cfe1d704918690/cffi-2.1.1-cp314-cp314-win_amd64.whl',
    '3222ba5d678f80a030e6afbcc33dc1ae5cb45facabb61cee2c7016b8432fde48',
  ),
  (
    'https://files.pythonhosted.org/packages/6d/39/5eec3296860b94ac20bb8ed807725b88f6adfab3f343df592afd975f5f86/certifi-2026.11.20-py3-none-any.whl',
    '7422df25243767b9877031a2248cb14d09ddac9beee846f4cef3d5c9191d488f',
  ),
];
