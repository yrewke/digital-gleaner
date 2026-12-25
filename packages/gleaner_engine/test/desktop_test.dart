// The process guard of the command line program, on a real process.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gleaner_engine/desktop.dart' show createDesktopEngine;
import 'package:gleaner_engine/src/desktop.dart';
import 'package:gleaner_engine/src/engine.dart';

void main() {
  test('the guard gets the process, and its end function runs on kill and at the end', () async {
    final pids = <int>[];
    var ends = 0;
    final runner = DesktopRunner(() => Platform.resolvedExecutable, guard: (pid) {
      pids.add(pid);
      return () => ends++;
    });
    final run = await runner.start(['--version']);
    await run.result;
    expect([pids.length, ends], [1, 1]);
    await run.kill();
    expect(ends, 2);
  });

  test('a private folder keeps reaped ids out of the shared data', () async {
    final root = Directory.systemTemp.createTempSync('gleaner_private');
    addTearDown(() => root.deleteSync(recursive: true));
    Future<YtDlpEngine> engine(Directory? private) =>
        createDesktopEngine(dataDir: '${root.path}/data', bundledYtDlp: '${root.path}/engine/yt-dlp.exe', privateDir: private);
    final shared = await engine(null), own = await engine(Directory('${root.path}/run-1'));
    expect([shared.archive.file.path, shared.workDir.path], ['${root.path}/data/engine/reaped.txt', '${Directory.systemTemp.path}/gleaner_reaps']);
    expect([own.archive.file.path, own.workDir.path], ['${root.path}/run-1/reaped.txt', '${root.path}/run-1']);
  });
}
