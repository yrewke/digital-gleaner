// Fetches the pinned Windows binaries for bundling into the Windows build:
// the onedir yt-dlp_win.zip (unpacked), deno.exe, qjs.exe and the reader with
// its own Python (reader/).
//
//   dart run tool/fetch_windows_bins.dart <out-dir>   (from packages/gleaner_engine)
//
// Every download is checked against the SHA-256 in lib/src/pins.dart; any
// mismatch stops with exit code 1 and writes nothing to <out-dir>.
// Unpacking uses tar.exe, which ships with Windows 10+ and GitHub runners.

import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:gleaner_engine/src/pins.dart';
import 'package:gleaner_engine/src/updater.dart' show IoHttp;

Future<void> main(List<String> args) async {
  if (args.length != 1) {
    stderr.writeln('usage: dart run tool/fetch_windows_bins.dart <out-dir>');
    exit(64);
  }
  final out = Directory(args.single);
  final denoLicense = File('licenses/deno.txt'); // relative: run from the package folder
  if (!denoLicense.existsSync()) {
    stderr.writeln('licenses/deno.txt not found: run from packages/gleaner_engine');
    exit(64);
  }
  final http = IoHttp();

  Future<List<int>> fetch(String url, String sha) async {
    stdout.writeln('GET $url');
    final bytes = await http.get(Uri.parse(url));
    final got = sha256.convert(bytes).toString();
    if (got != sha) {
      stderr.writeln('SHA-256 mismatch for $url\n  want $sha\n  got  $got');
      exit(1);
    }
    return bytes;
  }

  final zip = await fetch(ytDlpWinZipUrl, ytDlpWinZipSha256);
  final qjs = await fetch(quickJsUrl, quickJsSha256);
  final deno = await fetch(denoWinZipUrl, denoWinZipSha256);
  final python = await fetch(pythonWinZipUrl, pythonWinZipSha256);
  final wheels = [for (final (url, sha) in pythonWheels) (url.split('/').last, await fetch(url, sha))];

  // Unpack into a fresh temp folder, then move into place, so a failure
  // never leaves a half-filled <out-dir>.
  final tmp = Directory.systemTemp.createTempSync('gleaner_bins_');
  try {
    final unpacked = Directory('${tmp.path}/out')..createSync();
    Directory('${unpacked.path}/reader').createSync();
    for (final (name, bytes, exe) in [
      ('yt-dlp_win.zip', zip, 'yt-dlp.exe'),
      ('deno.zip', deno, 'deno.exe'),
      ('python.zip', python, 'reader/python.exe'),
    ]) {
      final zipFile = File('${tmp.path}/$name')..writeAsBytesSync(bytes);
      final r = await Process.run('tar', ['-xf', zipFile.path, '-C', File('${unpacked.path}/$exe').parent.path]);
      if (r.exitCode != 0 || !File('${unpacked.path}/$exe').existsSync()) {
        throw StateError('Unpack failed for $name: ${r.stderr}');
      }
    }
    for (final (name, bytes) in wheels) {
      File('${tmp.path}/$name').writeAsBytesSync(bytes);
    }
    // The shipped Python assembles and then tests its own folder.
    final readerPython = '${unpacked.path}/reader/python.exe';
    for (final args in [
      ['tool/pack_reader.py', 'windows', '${unpacked.path}/reader', for (final (name, _) in wheels) '${tmp.path}/$name'],
      ['-m', 'gleaner_host', 'gleaner_reader', '--', '--self-test'],
    ]) {
      final r = await Process.run(readerPython, args);
      if (r.exitCode != 0) throw StateError('reader: ${r.stdout}${r.stderr}');
    }
    final denoExe = File('${unpacked.path}/deno.exe');
    if (sha256.convert(denoExe.readAsBytesSync()).toString() != denoExeSha256) {
      throw StateError('deno.exe in the verified zip does not match denoExeSha256');
    }
    denoLicense.copySync('${unpacked.path}/deno-LICENSE.txt');
    File('${unpacked.path}/qjs.exe').writeAsBytesSync(qjs);
    if (out.existsSync()) out.deleteSync(recursive: true);
    out.parent.createSync(recursive: true);
    try {
      unpacked.renameSync(out.path);
    } on FileSystemException {
      await _copyTree(unpacked, out); // rename fails across drives
    }
  } finally {
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  }
  stdout.writeln('yt-dlp $ytDlpTag, Deno $denoTag, QuickJS-ng $quickJsTag and the reader ready in ${out.path}');
}

Future<void> _copyTree(Directory from, Directory to) async {
  for (final e in from.listSync(recursive: true)) {
    final rel = e.path.substring(from.path.length);
    if (e is Directory) {
      Directory('${to.path}$rel').createSync(recursive: true);
    } else if (e is File) {
      File('${to.path}$rel').parent.createSync(recursive: true);
      e.copySync('${to.path}$rel');
    }
  }
}
