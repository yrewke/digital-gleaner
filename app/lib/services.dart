import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/services.dart';
import 'package:gleaner_core/gleaner_core.dart';
import 'package:gleaner_ui/gleaner_ui.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

import 'engine_setup.dart';
import 'file_export_sink.dart';

/// [engine] is for tests; the app uses the real engine for this platform.
Future<GleanerServices> createServices(
  KeyValueStore store, {
  GleanerEngine? engine,
}) async {
  final diagnostics = DiagnosticsLog();
  final observedEngine = _ObservedEngine(
    engine ??
        await createAppEngine(
          onDiagnostic: (detail) => diagnostics.record(
            GleanerError(ErrorCode.unknown, detail: detail),
          ),
        ),
    diagnostics,
  );
  final settings = SettingsController(store);
  final history = ReapHistory(store);
  final queue = ReapQueue(engine: observedEngine, store: store);
  await settings.load();
  await history.load();
  // Wait for the lifecycle observer before dispatching restored work.
  await queue.setHeld(true);
  return GleanerServices(
    engine: engine ?? observedEngine,
    settings: settings,
    queue: queue,
    history: history,
    exportSink: FileExportSink(settings),
    settingsStore: store,
    diagnostics: diagnostics,
    defaultSaveFolder: () async => path.join(
      (await getApplicationDocumentsDirectory()).path,
      'Digital Gleaner',
    ),
    pickSaveFolder: Platform.isWindows ? () => getDirectoryPath() : null,
    licenseTexts: engine != null
        ? const {}
        : Map.fromEntries(
            await Future.wait([
              for (final (name, asset) in _licenseAssets)
                rootBundle
                    .loadString(asset)
                    .then((contents) => MapEntry(name, contents)),
            ]),
          ),
  );
}

const _licenseAssets = [
  ('yt-dlp (Unlicense)', 'packages/gleaner_engine/licenses/yt-dlp.txt'),
  (
    'yt-dlp third-party licences',
    'packages/gleaner_engine/licenses/yt-dlp-third-party.txt',
  ),
  (
    'tiktok-scraper (MIT, Apache-2.0)',
    'packages/gleaner_engine/licenses/tiktok-scraper.txt',
  ),
  (
    'yt-dlp-ejs (Unlicense)',
    'packages/gleaner_engine/licenses/yt-dlp-ejs.txt',
  ),
  ('Chaquopy (MIT)', 'packages/gleaner_engine/licenses/chaquopy.txt'),
  ('Python (PSF-2.0)', 'packages/gleaner_engine/licenses/python.txt'),
  ('QuickJS-ng (MIT)', 'packages/gleaner_engine/licenses/quickjs-ng.txt'),
];

class _ObservedEngine implements GleanerEngine {
  _ObservedEngine(this._engine, this._diagnostics);

  final GleanerEngine _engine;
  final DiagnosticsLog _diagnostics;

  Future<T> _observe<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on GleanerError catch (error) {
      _diagnostics.record(error);
      rethrow;
    }
  }

  Stream<T> _observeEvents<T>(Stream<T> Function() call) {
    try {
      return call().handleError((Object error) {
        if (error is GleanerError) _diagnostics.record(error);
        throw error;
      });
    } on GleanerError catch (error) {
      _diagnostics.record(error);
      rethrow;
    }
  }

  @override
  List<OptionSpec> get options => _engine.options;

  @override
  VideoSummary? quickSummary(String url) {
    try {
      return _engine.quickSummary(url);
    } on GleanerError catch (error) {
      _diagnostics.record(error);
      rethrow;
    }
  }

  @override
  Future<Probe> probe(String url) => _observe(() => _engine.probe(url));

  @override
  Future<CollectionPage> list(ListRequest request) =>
      _observe(() => _engine.list(request));

  @override
  Stream<ReapEvent> reap(ReapRequest request) =>
      _observeEvents(() => _engine.reap(request));

  @override
  Future<EngineStatus> status() => _observe(_engine.status);

  @override
  Stream<UpdateEvent> update() => _observeEvents(_engine.update);
}
