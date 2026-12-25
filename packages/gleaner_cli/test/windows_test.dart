@TestOn('windows')
library;

import 'dart:io';

import 'package:gleaner_cli/src/call.dart';
import 'package:gleaner_cli/src/job.dart';
import 'package:gleaner_engine/desktop.dart';
import 'package:test/test.dart';

/// A copy of ping.exe under its own name, so that it can be counted.
File program(Directory dir, String name) => File(r'C:\Windows\System32\PING.EXE').copySync('${dir.path}\\$name.exe');

Future<int> count(String name) async =>
    RegExp(RegExp.escape(name)).allMatches((await Process.run('tasklist', ['/fi', 'imagename eq $name.exe', '/fo', 'csv'])).stdout as String).length;

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('gleaner_win'));
  tearDown(() async {
    // Windows holds the file of an ended program for a moment.
    for (var tries = 20;; tries--) {
      try {
        return dir.deleteSync(recursive: true);
      } on FileSystemException {
        if (tries == 0) rethrow;
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
    }
  });

  test('ending a process ends what it started', () async {
    program(dir, 'glnrtree');
    final p = await Process.start('cmd', ['/c', '${dir.path}\\glnrtree.exe -n 60 127.0.0.1 & rem']);
    final end = endWithTree(p.pid);
    p.stdout.drain<void>();
    await Future<void>.delayed(const Duration(seconds: 1));
    expect(await count('glnrtree'), 1);
    end();
    end();
    await p.exitCode.timeout(const Duration(seconds: 2));
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(await count('glnrtree'), 0);
  });

  test('a process that starts after its step ended is ended at once', () async {
    final call = Call();
    late Process late;
    final started = call.step(const Duration(milliseconds: 100), () async {
      await Future<void>.delayed(const Duration(milliseconds: 300));
      late = await Process.start('ping', ['-n', '60', '127.0.0.1']);
      Call.adopt(late.pid);
    });
    await expectLater(started, throwsA(isA<Stopped>()));
    await Future<void>.delayed(const Duration(milliseconds: 500));
    late.stdout.drain<void>();
    await late.exitCode.timeout(const Duration(seconds: 2));
  });

  test('a version folder in use stays whole', () async {
    final version = Directory('${dir.path}\\v1\\_internal')..createSync(recursive: true);
    File('${version.path}\\part.txt').writeAsStringSync('x');
    final exe = program(version.parent, 'glnrused');
    final p = await Process.start(exe.path, ['-n', '60', '127.0.0.1']);
    p.stdout.drain<void>();
    expect(deleteIfUnused(version.parent), isFalse);
    expect(File('${version.path}\\part.txt').existsSync(), isTrue);
    p.kill();
    await p.exitCode;
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(deleteIfUnused(version.parent), isTrue);
    expect(version.parent.existsSync(), isFalse);
  });

  test('a folder with an open file stays', () {
    final d = Directory('${dir.path}\\run')..createSync();
    final f = File('${d.path}\\in-use').openSync(mode: FileMode.write);
    expect(deleteIfUnused(d), isFalse);
    f.closeSync();
    expect(deleteIfUnused(d), isTrue);
  });
}
