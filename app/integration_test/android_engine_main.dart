// Checks the Android engine on an emulator or a phone, without a UI: cancel,
// runtime update and rollback, QuickJS. A plain app, not a flutter_test, so it
// runs as a profile build. Results go to the log; tool/emulator_test.sh reads them.
//
//   flutter build apk --profile -t integration_test/android_engine_main.dart
//
// ignore_for_file: implementation_imports

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:gleaner_core/gleaner_core.dart';
import 'package:gleaner_engine/gleaner_engine.dart';
import 'package:gleaner_engine/src/android.dart';
import 'package:gleaner_engine/src/engine.dart' show smokeTest;
import 'package:gleaner_engine/src/pins.dart';
import 'package:gleaner_engine/src/python.dart';
import 'package:gleaner_engine/src/runner.dart';
import 'package:gleaner_engine/src/updater.dart';

/// The contract: a cancelled reap stops within this time.
const cancelLimit = Duration(seconds: 2);

void log(String line) {
  for (final part in const LineSplitter().convert(line)) {
    // ignore: avoid_print
    print('ENGINE $part');
  }
}

var _failed = 0;

Future<void> check(String name, Future<String> Function() body) async {
  final watch = Stopwatch()..start();
  try {
    final note = await body().timeout(const Duration(minutes: 3));
    log('PASS $name (${watch.elapsedMilliseconds} ms) $note');
  } on Object catch (e, s) {
    _failed++;
    log('FAIL $name (${watch.elapsedMilliseconds} ms) $e\n${'$s'.split('\n').take(6).join('\n')}');
  }
}

void expect(bool ok, String problem) {
  if (!ok) throw StateError(problem);
}

/// A site that accepts a request and then never answers: the blocked read.
final class StalledServer {
  StalledServer._(this._server);
  final HttpServer _server;
  final _waiting = <Completer<void>>[];
  int hits = 0;

  static Future<StalledServer> start() async {
    final s = StalledServer._(await HttpServer.bind(InternetAddress.loopbackIPv4, 0));
    s._server.listen((r) {
      if (r.uri.path == '/clip.mp4') {
        r.response.headers.contentType = ContentType('video', 'mp4');
        r.response.contentLength = 4;
        r.response.add(r.method == 'HEAD' ? const [] : const [0, 0, 0, 0]);
        unawaited(r.response.close().catchError((_) {}));
        return;
      }
      s.hits++;
      for (final w in s._waiting) {
        w.complete();
      }
      s._waiting.clear();
    });
    return s;
  }

  String url(String path) => 'http://127.0.0.1:${_server.port}/$path';
  Future<void> nextHit() {
    final c = Completer<void>();
    _waiting.add(c);
    return c.future.timeout(const Duration(seconds: 60));
  }
}

/// Written to the phone and run by the engine. `block`: stay in one kind of
/// call for ever while a second thread keeps writing files, as an engine in
/// the middle of a reap could. `cooperative`: ask such a call to stop with an
/// exception from another thread, which is all one shared process allows.
const _probe = r'''
import ctypes, json, os, subprocess, threading, time

def blocked(kind, url):
    if kind == "python":
        while True:
            time.sleep(0.01)
    if kind == "socket":
        import urllib.request
        urllib.request.urlopen(url, timeout=30).read()
    if kind == "curl":
        from curl_cffi import requests
        requests.get(url, impersonate="chrome", timeout=30)
    if kind == "qjs":
        subprocess.run([url, "-e", "for (;;) {}"])

def write_files(folder):
    n = 0
    while True:
        n += 1
        with open(os.path.join(folder, f"part{n % 20}"), "w") as f:
            f.write(str(time.time()))
        time.sleep(0.02)

def main(args):
    if args[0] == "block":
        threading.Thread(target=write_files, args=(args[3],), daemon=True).start()
        print("blocking", flush=True)
        blocked(args[1], args[2])
        return 0
    result = {}
    for kind in ("python", "socket", "curl"):
        def body():
            try:
                blocked(kind, args[1])
            except BaseException as e:
                print(kind, "ended with", type(e).__name__, flush=True)
        t = threading.Thread(target=body, daemon=True)
        t.start()
        time.sleep(1.5)
        start = time.monotonic()
        ctypes.pythonapi.PyThreadState_SetAsyncExc(ctypes.c_ulong(t.ident), ctypes.py_object(KeyboardInterrupt))
        t.join(8)
        result[kind] = None if t.is_alive() else round(time.monotonic() - start, 3)
    print(json.dumps(result), flush=True)
    return 0
''';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ColoredBox(color: Color(0xFF05070A)));
  final paths = await androidInit();
  final box = Directory('${paths.cacheDir}/engine_check');
  if (box.existsSync()) box.deleteSync(recursive: true);
  box.createSync();
  final server = await StalledServer.start();
  final qjs = '${paths.nativeLibraryDir}/libqjs.so';

  // ---- start -------------------------------------------------------------
  final ytDlp = AndroidRunner('yt_dlp');
  for (final label in ['first call, Python starts', 'second call, Python loaded']) {
    await check('version: $label', () async {
      final r = await ytDlp.run(['--version']);
      expect(r.stdout.trim() == ytDlpTag, 'exit ${r.exitCode} out ${r.stdout} err ${r.stderr}');
      return r.stdout.trim();
    });
  }

  // ---- cancel ------------------------------------------------------------
  File('${box.path}/cancel_probe.py').writeAsStringSync(_probe);
  final probe = AndroidRunner('cancel_probe', libs: () => [box.path]);
  await check('cooperative stop, one process (seconds, null = still blocked after 8)', () async {
    final r = await probe.run(['cooperative', server.url('stall')]);
    expect(r.exitCode == 0, r.stderr);
    return const LineSplitter().convert(r.stdout).last;
  });
  for (final kind in ['python', 'socket', 'curl', 'qjs']) {
    for (var n = 1; n <= 3; n++) {
      await check('kill during $kind, try $n', () async {
        final work = Directory('${box.path}/work')..createSync();
        final hit = kind == 'socket' || kind == 'curl' ? server.nextHit() : null;
        final run = await probe.start(['block', kind, kind == 'qjs' ? qjs : server.url('stall'), work.path]);
        await run.lines.firstWhere((l) => l == 'blocking').timeout(const Duration(seconds: 60));
        await hit;
        await Future<void>.delayed(const Duration(milliseconds: 700));
        expect(work.listSync().isNotEmpty, 'the run wrote nothing');
        final watch = Stopwatch()..start();
        await run.kill();
        final r = await run.result;
        final took = watch.elapsed;
        work.deleteSync(recursive: true);
        await Future<void>.delayed(const Duration(milliseconds: 400));
        expect(!work.existsSync(), 'files came back after the kill');
        expect(r.exitCode != 0, 'exit code 0');
        expect(took < cancelLimit, 'took ${took.inMilliseconds} ms');
        final left = await Process.run('ps', ['-A', '-o', 'PID,ARGS']);
        expect(!'${left.stdout}'.contains('libqjs'), 'QuickJS still runs:\n${left.stdout}');
        return 'stopped in ${took.inMilliseconds} ms';
      });
    }
  }
  await check('a new run works after the kills', () async {
    final r = await ytDlp.run(['--version']);
    expect(r.stdout.trim() == ytDlpTag, '${r.exitCode} ${r.stderr}');
    return '';
  });

  // ---- the same through the real engine -------------------------------------
  final reasons = <String>[];
  final engine = await createEngine(onDiagnostic: reasons.add);
  final reaps = Directory('${paths.cacheDir}/reaps');
  await check('cancel a reap that waits for the network', () async {
    final hit = server.nextHit();
    final errors = <Object>[];
    final sub = engine.reap(ReapRequest(server.url('stall'))).listen((_) {}, onError: errors.add);
    await hit;
    await Future<void>.delayed(const Duration(milliseconds: 500));
    expect(reaps.listSync().isNotEmpty, 'no reap folder');
    final watch = Stopwatch()..start();
    await sub.cancel();
    while (reaps.listSync().isNotEmpty && watch.elapsed < const Duration(seconds: 10)) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(watch.elapsed < cancelLimit, 'took ${watch.elapsedMilliseconds} ms');
    expect(errors.isEmpty, '$errors');
    return 'folder gone after ${watch.elapsedMilliseconds} ms';
  });
  await check('a link check runs beside a reap and survives its cancel', () async {
    final hit = server.nextHit();
    final sub = engine.reap(ReapRequest(server.url('stall'))).listen((_) {}, onError: (_) {});
    await hit;
    final clip = ytDlp.run([...engine.config.base, '-J', server.url('clip.mp4')]);
    await sub.cancel();
    final r = await clip;
    expect(r.exitCode == 0, r.stderr);
    return '';
  });

  // ---- QuickJS -----------------------------------------------------------
  await check('yt-dlp finds QuickJS', () async {
    final r = await ytDlp.run([...engine.config.base, '-v', '-J', server.url('clip.mp4')]);
    final line = const LineSplitter().convert(r.stderr).firstWhere((l) => l.contains('JS runtimes'), orElse: () => r.stderr);
    expect(line.contains('quickjs'), line);
    return line;
  });

  // ---- the TikTok reader -----------------------------------------------------
  final reader = AndroidRunner('gleaner_reader');
  await check('reader starts and signs a request', () async {
    final version = await reader.run(['--version']);
    final test = await reader.run(['--self-test']);
    expect(test.exitCode == 0, test.stderr);
    final status = await engine.status();
    return '${version.stdout.trim()}, status parts ${status.parts}';
  });
  await check('real TikTok reap through the app engine', () async {
    Reap? reap;
    final request = ReapRequest(
      'https://www.tiktok.com/@nasa/video/7707774305056083213',
      const ReapSettings(preset: CommentPreset.light),
    );
    await for (final event in engine.reap(request)) {
      if (event is ReapDone) reap = event.reap;
    }
    expect(reap!.producedBy?.startsWith('tiktok-reader') ?? false, 'the reader did not run: $reasons');
    expect(reap.comments.isNotEmpty && reap.transcripts.isNotEmpty, 'warnings ${reap.warnings.map((w) => w.code)} $reasons');
    return '${reap.comments.length} comments of ${reap.video.commentCount}, '
        '${reap.transcripts.length} transcripts, ${reap.warnings.map((w) => '${w.code.name} ${w.detail}').toList()}';
  });

  // ---- update ------------------------------------------------------------
  final store = EngineStore(Directory('${box.path}/store'));
  final updated = AndroidRunner('yt_dlp', libs: () => pythonLibs(store));
  final target = PythonTarget('yt-dlp', AndroidRunner('gleaner_unpack'));
  Future<String> version() async => (await updated.run(['--version'])).stdout.trim();
  // YouTube refuses CI addresses, so this smoke test uses the local server.
  Future<String?> localSmoke(String want) async {
    final got = await version();
    if (got != want) return 'version is "$got"';
    final r = await updated.run([...engine.config.base, '-J', server.url('clip.mp4')]);
    return r.exitCode == 0 && (jsonDecode(r.stdout) as Map)['title'] == 'clip' ? null : 'exit ${r.exitCode} ${r.stderr}';
  }

  Future<UpdateFinished> update(Http http, Future<String?> Function(String) smoke) async =>
      await Updater(http: http, store: store, target: target, smokeTest: smoke).update().last as UpdateFinished;

  final http = _Recorded(IoHttp());
  await check('damaged download is refused', () async {
    final done = await update(_Damaged(http), localSmoke);
    expect(done.outcome == UpdateOutcome.failed && done.detail!.contains('SHA-256'), '${done.outcome} ${done.detail}');
    expect(await version() == ytDlpTag, 'version changed');
    return done.detail!;
  });
  await check('failed smoke test goes back to the bundled version', () async {
    final done = await update(http, (v) async => await localSmoke(v) ?? 'pretend it is broken');
    expect(done.outcome == UpdateOutcome.rolledBack && done.detail!.contains('pretend'), '${done.outcome} ${done.detail}');
    expect(await version() == ytDlpTag, 'version is ${await version()}');
    return done.detail!;
  });
  await check('newer yt-dlp from the official release', () async {
    final done = await update(http, localSmoke);
    expect(done.outcome == UpdateOutcome.updated, '${done.outcome} ${done.detail}');
    final now = await version();
    expect(now == done.version && now.compareTo(ytDlpTag) > 0, 'version is $now');
    return '$ytDlpTag to $now';
  });
  await check('manual rollback', () async {
    await Updater(http: http, store: store, target: target, smokeTest: localSmoke).rollBack();
    expect(await version() == ytDlpTag, 'version is ${await version()}');
    return '';
  });

  // ---- reported only: these depend on the address the device has ----------------
  final real = await smokeTest(ytDlp, engine.config, ytDlpTag);
  log('INFO the real smoke test (YouTube): ${real ?? 'pass'}');

  box.deleteSync(recursive: true);
  log('DONE failed=$_failed');
}

/// Downloads each file once: the checks reuse it.
final class _Recorded implements Http {
  _Recorded(this._http);
  final Http _http;
  final _seen = <Uri, List<int>>{};
  @override
  Future<List<int>> get(Uri url, {void Function(double fraction)? onProgress}) async => _seen[url] ??= await _http.get(url);
}

final class _Damaged implements Http {
  _Damaged(this._http);
  final Http _http;
  @override
  Future<List<int>> get(Uri url, {void Function(double fraction)? onProgress}) async {
    final bytes = await _http.get(url);
    return url.path.endsWith('/yt-dlp') ? [...bytes, 0] : bytes;
  }
}
