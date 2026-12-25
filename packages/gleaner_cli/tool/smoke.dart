// Checks a packaged build from outside, as a user and as an MCP client.
//
//   dart run tool/smoke.dart <package-dir>                       offline, for CI
//   dart run tool/smoke.dart <package-dir> <youtube> <tiktok>    also every command and tool, for real
//
// Prints one line per check and ends with 1 if any failed. Uses its own data
// folder, so a real installation is not touched.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

late final String exe;
late final Map<String, String> env;
var failures = 0;

void check(String name, bool ok, [Object? note]) {
  if (!ok) failures++;
  stdout.writeln('${ok ? 'ok  ' : 'FAIL'} $name${note == null ? '' : '  $note'}');
}

String short(Object? s) => '$s'.replaceAll(RegExp(r'\s+'), ' ').substring(0, '$s'.replaceAll(RegExp(r'\s+'), ' ').length.clamp(0, 230));

final arabic = RegExp('[\u0600-\u06FF]');

/// Programs that run from the package folder, the servers themselves left out.
Future<int> children() async {
  final dir = File(exe).parent.path.replaceAll("'", "''");
  final r = await Process.run('powershell', [
    '-NoProfile',
    '-Command',
    "@(Get-CimInstance Win32_Process | Where-Object { \$_.ExecutablePath -and \$_.ExecutablePath.StartsWith('$dir\\engine') }).Count",
  ]);
  return int.parse('${r.stdout}'.trim());
}

final class Client {
  Client._(this.process) {
    process.stdout.transform(utf8.decoder).transform(const LineSplitter()).listen((l) {
      final m = (jsonDecode(l) as Map).cast<String, Object?>();
      all.add(m);
      if (m['id'] != null) waiting.remove(m['id'])?.complete(m);
    });
    process.stderr.transform(utf8.decoder).listen(errors.write);
  }
  static Future<Client> start() async => Client._(await Process.start(exe, ['mcp'], environment: env));

  final Process process;
  final all = <Map<String, Object?>>[];
  final errors = StringBuffer();
  final waiting = <Object, Completer<Map<String, Object?>>>{};
  var _id = 0;

  void post(Map<String, Object?> m) => process.stdin.add(utf8.encode('${jsonEncode({'jsonrpc': '2.0', ...m})}\n'));

  (int, Future<Map<String, Object?>>) ask(String method, [Map<String, Object?> params = const {}]) {
    final id = ++_id;
    final c = waiting[id] = Completer();
    post({'id': id, 'method': method, 'params': params});
    return (id, c.future);
  }

  Future<List<Object?>> hello() async {
    await ask('initialize', {'protocolVersion': '2025-11-25', 'capabilities': <String, Object?>{}, 'clientInfo': {'name': 'smoke', 'version': '1'}}).$2;
    post({'method': 'notifications/initialized'});
    return ((await ask('tools/list').$2)['result']! as Map)['tools'] as List;
  }

  Future<(bool, Map<String, Object?>, int)> tool(String name, Map<String, Object?> args) async {
    final r = (await ask('tools/call', {'name': name, 'arguments': args, '_meta': {'progressToken': name}}).$2)['result']! as Map;
    final text = ((r['content'] as List).single as Map)['text'] as String;
    return (r['isError'] as bool, (jsonDecode(text) as Map).cast<String, Object?>(), text.length);
  }

  /// Closes stdin and returns the milliseconds until the server is gone.
  Future<int> close() async {
    final t = Stopwatch()..start();
    await process.stdin.close();
    await process.exitCode.timeout(const Duration(seconds: 10));
    return t.elapsedMilliseconds;
  }
}

Future<(int, String, String)> run(List<String> args) async {
  final r = await Process.run(exe, args, environment: env, stdoutEncoding: utf8, stderrEncoding: utf8);
  return (r.exitCode, r.stdout as String, r.stderr as String);
}

Future<void> main(List<String> args) async {
  exe = '${Directory(args[0]).absolute.resolveSymbolicLinksSync()}\\gleaner.exe';
  final data = Directory.systemTemp.createTempSync('gleaner_smoke');
  env = {'GLEANER_DATA_DIR': '${data.path}\\data', 'GLEANER_PACK_DIR': '${data.path}\\packs'};
  try {
    await offline();
    if (args.length == 3) await online(args[1], args[2], data.path);
  } finally {
    await Future<void>.delayed(const Duration(milliseconds: 500));
    try {
      data.deleteSync(recursive: true);
    } on FileSystemException catch (e) {
      stdout.writeln('left behind: ${e.path}');
    }
  }
  stdout.writeln(failures == 0 ? 'all ok' : '$failures failed');
  exit(failures == 0 ? 0 : 1);
}

Future<void> offline() async {
  final (v, out, _) = await run(['--version']);
  check('version', v == 0 && out.startsWith('gleaner '), out.trim());
  final (u, uOut, _) = await run(['info']);
  check('wrong arguments', u == 2 && uOut.isEmpty);
  final (s, sOut, sErr) = await run(['status', '--json']);
  check('status', s == 0 && (jsonDecode(sOut) as Map)['ready'] == true && '${(jsonDecode(sOut) as Map)['parts']}'.split(',').length == 2, short(sOut + sErr));

  final times = <int>[];
  for (var i = 0; i < 6; i++) {
    final t = Stopwatch()..start();
    final c = await Client.start();
    final tools = await c.hello();
    times.add(t.elapsedMilliseconds);
    if (i == 0) check('tools/list', tools.length == 7);
    final gone = await c.close();
    if (i == 0) check('server ends when stdin closes', gone < 3000, '$gone ms');
  }
  check('start to tools/list', times.last < 5000, '$times ms');
}

Future<void> online(String yt, String tt, String data) async {
  // Command line.
  final channel = <String>[];
  for (final (args, codes, sees) in <(List<String>, Set<int>, Pattern)>[
    (['info', yt, '--json'], {0}, '"title"'),
    (['info', tt], {0}, 'title: '),
    (['transcript', yt], {0}, '[00:'),
    (['transcript', tt], {0, 3, 4}, ''),
    (['comments', yt, '--max', '10', '--replies', '1'], {0}, ' likes'),
    (['comments', tt, '--max', '10', '--json'], {0, 3}, '"comments_read"'),
    (['reap', yt, '--comments', 'none', '--lang', 'orig', '-f', 'csv'], {0}, '"transcript"'),
    (['reap', tt, '--comments', 'light', '-f', 'md'], {0, 3}, '# '),
    (['reap', tt, '--comments', 'none', '-o', data], {0, 3}, ''),
    (['search', 'me at the zoo', '--max', '3'], {0}, 'youtube.com/watch'),
  ]) {
    final t = Stopwatch()..start();
    final (code, out, err) = await run(args);
    if (args.first == 'info' && args.last == '--json' && code == 0) channel.add((jsonDecode(out) as Map)['channel_url'] as String);
    check('cli ${args.first} ${args.skip(1).join(' ')}', codes.contains(code) && out.contains(sees), 'exit $code, ${t.elapsed.inSeconds} s, ${short(out)} | ${short(err.trim().split('\n').last)}');
  }
  final (l, lOut, _) = await run(['list', channel.single, '--max', '5']);
  check('cli list', l == 0 && lOut.trim().split('\n').length == 5, short(lOut));
  final (n, _, nErr) = await run(['info', channel.single]);
  check('cli refuses a channel as a video', n == 5, short(nErr));

  // Two servers at once, every tool.
  final a = await Client.start(), b = await Client.start();
  await Future.wait([a.hello(), b.hello()]);
  Future<void> tool(Client c, String name, Map<String, Object?> args, bool Function(Map<String, Object?>) good) async {
    final t = Stopwatch()..start();
    final (bad, r, size) = await c.tool(name, args);
    check('mcp $name ${args.values.first}', !bad && r['note'] != null && good(r), '${t.elapsed.inSeconds} s, $size chars, ${short({...r}..remove('note'))}');
  }

  bool some(Object? list) => list is List && list.isNotEmpty;
  await Future.wait([
    tool(a, 'video_info', {'url': yt}, (r) => r['title'] != null),
    tool(b, 'tiktok_info', {'url': tt}, (r) => r['saves'] != null),
  ]);
  await Future.wait([
    tool(a, 'transcript', {'url': yt, 'max_chars': 3000}, (r) => some(r['transcripts'])),
    tool(b, 'comments', {'url': tt, 'max': 10}, (r) => some(r['comments']) && '${r['comments_read']}'.contains(' of ')),
  ]);
  await Future.wait([
    tool(a, 'comments', {'url': yt, 'max': 10, 'sort': 'new'}, (r) => some(r['comments'])),
    tool(b, 'search', {'query': 'me at the zoo', 'max': 3}, (r) => some(r['videos'])),
  ]);
  await Future.wait([
    tool(a, 'channel_videos', {'channel_url': channel.single, 'max': 5}, (r) => some(r['videos'])),
    tool(b, 'save_pack', {'url': tt, 'comments': 'light', 'format': 'md'}, (r) => File('${r['file']}').existsSync()),
  ]);
  check('progress messages', a.all.any((m) => m['method'] == 'notifications/progress'));
  check('Arabic through MCP (if the videos have any)', arabic.hasMatch(jsonEncode(a.all) + jsonEncode(b.all)));

  // Cancel, then a closed stdin, each during a call.
  Future<void> interrupted(Client c, String how, Future<void> Function(int id) stop) async {
    final (id, answer) = c.ask('tools/call', {'name': 'comments', 'arguments': {'url': yt, 'max': 2000}});
    unawaited(answer);
    await Future<void>.delayed(const Duration(seconds: 4));
    final before = await children();
    await stop(id);
    await Future<void>.delayed(const Duration(milliseconds: 700));
    check('$how leaves no process', before > 0 && await children() == 0 && !c.all.any((m) => m['id'] == id), '$before before');
  }

  await interrupted(a, 'cancel', (id) async => a.post({'method': 'notifications/cancelled', 'params': {'requestId': id}}));
  await interrupted(a, 'closing stdin', (_) async => a.close());
  await interrupted(b, 'killing the server', (_) async => b.process.kill());
}
