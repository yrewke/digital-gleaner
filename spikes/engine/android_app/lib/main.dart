// Engine spike (P0-B). One screen, one button: runs every spike step on the
// current platform and logs result + timing. Android talks to
// youtubedl-android over a MethodChannel; Windows runs yt-dlp.exe with Process.
// Results also go to `spike-results.json` in the output folder and to
// debugPrint (read on the phone with `adb logcat -s flutter`).

import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

const ytVideo = 'https://www.youtube.com/watch?v=jNQXAC9IVRw'; // manual subs, chapters, comments
const ytAuto = 'https://www.youtube.com/watch?v=aircAruvnKk'; // auto captions en-orig
const tiktok = 'https://www.tiktok.com/@scout2015/video/6718335390845095173';

void main() => runApp(const MaterialApp(home: SpikePage()));

/// Raw result of one yt-dlp run.
class Run {
  Run(this.exitCode, this.out, this.err, this.ms);
  final int exitCode;
  final String out;
  final String err;
  final int ms;
}

/// What differs per platform. The real engine has the same split.
abstract class Runner {
  Future<Map<String, Object?>> init();
  Future<Run> run(List<String> args);
  Future<Map<String, Object?>> update();
  String get outDir;
  String get cacheDir;
}

class AndroidRunner implements Runner {
  static const _ch = MethodChannel('spike/ytdlp');
  late String _files, _cache;

  @override
  Future<Map<String, Object?>> init() async {
    final m = Map<String, Object?>.from(await _ch.invokeMethod('init'));
    _files = m['filesDir'] as String;
    _cache = m['cacheDir'] as String;
    return m;
  }

  @override
  Future<Run> run(List<String> args) async {
    final m = Map<String, Object?>.from(await _ch.invokeMethod('run', {'args': args}));
    return Run(m['exitCode'] as int, m['out'] as String, m['err'] as String, (m['ms'] as num).toInt());
  }

  @override
  Future<Map<String, Object?>> update() async =>
      Map<String, Object?>.from(await _ch.invokeMethod('update', {'channel': 'stable'}));

  @override
  String get outDir => '$_files/spike-out';
  @override
  String get cacheDir => '$_cache/yt-dlp';
}

class WindowsRunner implements Runner {
  /// `flutter run -d windows` starts in android_app/, so the verified binary
  /// from the shell spike sits at ../windows/bin. Override with SPIKE_YTDLP.
  String exe = Platform.environment['SPIKE_YTDLP'] ?? '${Directory.current.path}\\..\\windows\\bin\\yt-dlp.exe';

  @override
  Future<Map<String, Object?>> init() async => {'exe': exe, 'exists': File(exe).existsSync()};

  @override
  Future<Run> run(List<String> args) async {
    final sw = Stopwatch()..start();
    final r = await Process.run(exe, args, stdoutEncoding: utf8, stderrEncoding: utf8);
    return Run(r.exitCode, r.stdout as String, r.stderr as String, sw.elapsedMilliseconds);
  }

  /// Desktop updater proof: download the latest yt-dlp.exe next to the active
  /// one, check it against SHA2-256SUMS, smoke-test it, then swap and keep the
  /// old one as yt-dlp.prev.exe. Mirrors the planned gleaner_engine updater.
  @override
  Future<Map<String, Object?>> update() async {
    final sw = Stopwatch()..start();
    const base = 'https://github.com/yt-dlp/yt-dlp/releases/latest/download';
    final dir = File(exe).parent.path;
    final sums = utf8.decode(await _get('$base/SHA2-256SUMS'));
    final want = RegExp(r'^([0-9a-f]{64})\s+\*?yt-dlp\.exe$', multiLine: true).firstMatch(sums)?.group(1);
    final bytes = await _get('$base/yt-dlp.exe');
    final got = await _sha256(bytes);
    if (want == null || got != want) return {'status': 'HASH_MISMATCH', 'want': want, 'got': got};
    final next = File('$dir\\yt-dlp.next.exe')..writeAsBytesSync(bytes);
    final smoke = await Process.run(next.path, ['--version']);
    if (smoke.exitCode != 0) {
      next.deleteSync();
      return {'status': 'SMOKE_FAILED'};
    }
    final prev = File('$dir\\yt-dlp.prev.exe');
    if (prev.existsSync()) prev.deleteSync();
    File(exe).renameSync(prev.path);
    next.renameSync(exe);
    return {'status': 'DONE', 'version': (smoke.stdout as String).trim(), 'sha256': got, 'ms': sw.elapsedMilliseconds};
  }

  Future<List<int>> _get(String url) async {
    final c = HttpClient();
    try {
      final res = await (await c.getUrl(Uri.parse(url))).close(); // follows redirects
      if (res.statusCode != 200) throw HttpException('HTTP ${res.statusCode}', uri: Uri.parse(url));
      return [for (final chunk in await res.toList()) ...chunk];
    } finally {
      c.close();
    }
  }

  /// No crypto package in the spike: use Windows certutil.
  Future<String> _sha256(List<int> bytes) async {
    final tmp = File('${Directory.systemTemp.path}\\spike-sha.bin')..writeAsBytesSync(bytes);
    final r = await Process.run('certutil', ['-hashfile', tmp.path, 'SHA256']);
    tmp.deleteSync();
    return (r.stdout as String).split('\n')[1].replaceAll(' ', '').trim().toLowerCase();
  }

  @override
  String get outDir => '${Directory.current.path}\\..\\windows\\out-app';
  @override
  String get cacheDir => '${Directory.current.path}\\..\\windows\\cache';
}

class SpikePage extends StatefulWidget {
  const SpikePage({super.key});
  @override
  State<SpikePage> createState() => _SpikePageState();
}

class _SpikePageState extends State<SpikePage> {
  final Runner r = Platform.isAndroid ? AndroidRunner() : WindowsRunner();
  final log = <String>[];
  final results = <String, Object?>{};
  bool busy = false;

  void say(String s) {
    debugPrint('SPIKE $s');
    setState(() => log.add(s));
  }

  /// Base args every call gets: no user config, keep yt-dlp's player cache.
  List<String> base() => ['--ignore-config', '--no-progress', '--cache-dir', r.cacheDir];

  Future<void> step(String name, Future<Map<String, Object?>> Function() body) async {
    say('> $name');
    try {
      final v = await body();
      results[name] = v;
      say('  $v');
    } catch (e) {
      results[name] = {'error': '$e'};
      say('  ERROR $e');
    }
  }

  Future<Map<String, Object?>> ytdlp(List<String> args, Map<String, Object?> Function(Run) read) async {
    final run = await r.run([...base(), ...args]);
    final errTail = run.err.trim().split('\n').where((l) => l.contains('ERROR') || l.contains('WARNING')).take(5).toList();
    return {'exit': run.exitCode, 'ms': run.ms, if (errTail.isNotEmpty) 'errors': errTail, if (run.exitCode == 0) ...read(run)};
  }

  Future<void> runAll() async {
    setState(() => busy = true);
    await step('init', r.init);
    Directory(r.outDir).createSync(recursive: true);
    final out = r.outDir;

    Future<void> version(String name) => step(name, () => ytdlp(['--version'], (x) => {'version': x.out.trim()}));
    await version('version.bundled');

    // Which JS runtime and PO token providers does this build see?
    await step('yt.verbose', () => ytdlp(['-v', '--simulate', ytVideo], (x) => {
          'lines': x.err.split('\n').where((l) => RegExp(r'JS runtimes|\[jsc|\[pot\]|WARNING|Python|yt-dlp version').hasMatch(l)).take(15).toList(),
        }));

    await step('yt.info', () => ytdlp(['-J', '--skip-download', ytVideo], (x) {
          final j = jsonDecode(x.out) as Map<String, dynamic>;
          return {
            'bytes': x.out.length,
            'title': j['title'],
            'chapters': (j['chapters'] as List?)?.length,
            'subs': (j['subtitles'] as Map?)?.keys.toList(),
            'autoCaptions': (j['automatic_captions'] as Map?)?.length,
          };
        }));

    await step('yt.autoVtt', () => ytdlp([
          '--skip-download', '--write-auto-subs', '--sub-langs', 'en-orig', '--sub-format', 'vtt',
          '-o', '$out/auto.%(id)s.%(ext)s', ytAuto,
        ], (x) {
          final f = File('$out/auto.aircAruvnKk.en-orig.vtt');
          if (!f.existsSync()) return {'file': 'missing'};
          final t = f.readAsStringSync();
          return {'bytes': t.length, 'cues': '-->'.allMatches(t).length};
        }));

    await step('yt.comments100', () => ytdlp([
          '--skip-download', '--write-comments', '--write-info-json',
          '--extractor-args', 'youtube:max_comments=100,all,100,0;comment_sort=top',
          '-o', '$out/c.%(id)s.%(ext)s', ytVideo,
        ], (x) {
          final f = File('$out/c.jNQXAC9IVRw.info.json');
          if (!f.existsSync()) return {'file': 'missing'};
          final j = jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
          final c = (j['comments'] as List?) ?? const [];
          return {'bytes': f.lengthSync(), 'comments': c.length, 'first': c.isEmpty ? null : (c.first as Map)['text']};
        }));

    await step('tiktok.info', () => ytdlp(['-J', tiktok], (x) {
          final j = jsonDecode(x.out) as Map<String, dynamic>;
          return {'title': j['title'], 'uploader': j['uploader'], 'comment_count': j['comment_count']};
        }));

    await step('update', r.update);
    await version('version.updated');
    // Smoke test after update: the same cheap info call the real updater uses.
    await step('smoke.afterUpdate', () => ytdlp(['-J', '--skip-download', ytVideo], (x) => {'title': (jsonDecode(x.out) as Map)['title']}));

    File('$out/spike-results.json').writeAsStringSync(const JsonEncoder.withIndent('  ').convert(results));
    say('DONE. Results: $out/spike-results.json');
    setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text('Engine spike (${Platform.operatingSystem})')),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: busy ? null : runAll,
          label: Text(busy ? 'Running...' : 'Run all'),
        ),
        body: ListView(
          padding: const EdgeInsets.all(12),
          children: [for (final l in log) SelectableText(l, style: const TextStyle(fontFamily: 'monospace', fontSize: 12))],
        ),
      );
}
