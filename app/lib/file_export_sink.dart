import 'dart:io';

import 'package:flutter/services.dart';
import 'package:gleaner_core/gleaner_core.dart';
import 'package:gleaner_ui/gleaner_ui.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

class FileExportSink implements ExportSink {
  const FileExportSink(this._settings);

  final SettingsController _settings;

  @override
  Future<String> save(String fileName, List<int> bytes) async {
    if (fileName.isEmpty ||
        fileName == '.' ||
        fileName == '..' ||
        fileName.contains(RegExp(r'[/\\:]'))) {
      throw ArgumentError.value(fileName, 'fileName', 'Expected a file name');
    }
    final folder =
        _settings.current.saveFolder ??
        path.join(
          (await getApplicationDocumentsDirectory()).path,
          'Digital Gleaner',
        );
    final file = File(path.absolute(folder, fileName));
    await file.parent.create(recursive: true);
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  }

  @override
  Future<void> copyText(String text) =>
      Clipboard.setData(ClipboardData(text: text));
}
