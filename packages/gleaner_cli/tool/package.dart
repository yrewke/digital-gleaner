// Builds the folder that ships: gleaner.exe, engine/, licences and the manual.
//
//   dart run tool/package.dart <engine-dir> <out-dir>   (from packages/gleaner_cli)
//
// <engine-dir> comes from gleaner_engine's tool/fetch_windows_bins.dart.
// <out-dir> must not exist yet.

import 'dart:convert';
import 'dart:io';

Future<void> main(List<String> args) async {
  if (args.length != 2 || Directory(args[1]).existsSync() || !File('${args[0]}/yt-dlp.exe').existsSync()) {
    stderr.writeln('usage: dart run tool/package.dart <engine-dir> <new out-dir>');
    exit(64);
  }
  final out = Directory(args[1])..createSync(recursive: true);
  final r = await Process.run(Platform.resolvedExecutable, ['compile', 'exe', 'bin/gleaner.dart', '-o', '${out.path}/gleaner.exe']);
  if (r.exitCode != 0) throw StateError('${r.stdout}${r.stderr}');
  copyTree(Directory(args[0]), '${out.path}/engine');
  copyTree(Directory('../gleaner_engine/licenses'), '${out.path}/licenses/engine');
  for (final (from, to) in [('LICENSE', 'LICENSE'), ('NOTICE', 'NOTICE'), ('docs/CLI-MCP.md', 'README.md')]) {
    File('../../$from').copySync('${out.path}/$to');
  }
  File('${out.path}/licenses/dart-packages.txt').writeAsStringSync(dartLicenses());
}

void copyTree(Directory from, String to) {
  for (final f in from.listSync(recursive: true).whereType<File>()) {
    final target = File('$to${f.path.substring(from.path.length)}');
    target.parent.createSync(recursive: true);
    f.copySync(target.path);
  }
}

/// Licences of Dart and of the packages compiled into gleaner.exe.
String dartLicenses() {
  final config = jsonDecode(File('.dart_tool/package_config.json').readAsStringSync()) as Map;
  final text = StringBuffer('Dart SDK\n\n${File('${File(Platform.resolvedExecutable).parent.parent.path}/LICENSE').readAsStringSync()}\n');
  for (final p in (config['packages'] as List).cast<Map<String, Object?>>()) {
    if (!const {'args', 'ffi', 'crypto', 'typed_data', 'collection'}.contains(p['name'])) continue;
    text.write('\n----\n${p['name']}\n\n${File('${Uri.parse(p['rootUri']! as String).toFilePath()}/LICENSE').readAsStringSync()}\n');
  }
  return '$text';
}
