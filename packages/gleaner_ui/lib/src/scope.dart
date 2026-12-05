import 'package:flutter/widgets.dart';
import 'package:gleaner_core/gleaner_core.dart';

class GCollectionQueued extends Notification {
  const GCollectionQueued(this.ids);

  final List<String> ids;
}

abstract interface class ExportSink {
  Future<String> save(String fileName, List<int> bytes);
  Future<void> copyText(String text);
}

class GleanerServices {
  GleanerServices({
    required this.engine,
    required this.settings,
    required this.queue,
    required this.history,
    required this.exportSink,
    this.licenseTexts = const {},
    this.defaultSaveFolder,
    this.pickSaveFolder,
    KeyValueStore? settingsStore,
    DiagnosticsLog? diagnostics,
  }) : _settingsStore = settingsStore ?? MemoryStore(),
       diagnostics = diagnostics ?? DiagnosticsLog();

  final GleanerEngine engine;
  final SettingsController settings;
  final ReapQueue queue;
  final ReapHistory history;
  final ExportSink exportSink;
  final Map<String, String> licenseTexts;
  final Future<String> Function()? defaultSaveFolder;
  final Future<String?> Function()? pickSaveFolder;
  final DiagnosticsLog diagnostics;
  final KeyValueStore _settingsStore;

  Future<bool> hasOptionConsent(String id) async =>
      await _settingsStore.read('optionConsent.$id') == 'true';

  Future<void> allowOption(String id) =>
      _settingsStore.write('optionConsent.$id', 'true');
}

class DiagnosticsLog extends ChangeNotifier {
  final _details = <String>[];

  List<String> get details => List.unmodifiable(_details);

  void record(GleanerError error) {
    final detail = error.detail;
    if (detail == null || detail.isEmpty) return;
    if (_details.length == 20) _details.removeAt(0);
    _details.add(detail);
    notifyListeners();
  }
}

class GleanerScope extends InheritedWidget {
  const GleanerScope({super.key, required this.services, required super.child});

  final GleanerServices services;

  static GleanerServices of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<GleanerScope>()!.services;

  @override
  bool updateShouldNotify(GleanerScope oldWidget) =>
      services != oldWidget.services;
}
