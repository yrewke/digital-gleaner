import 'package:gleaner_core/gleaner_core.dart';
import 'package:gleaner_ui/gleaner_ui.dart';

import 'engine_setup.dart';
import 'file_export_sink.dart';

/// [engine] is for tests; the app uses the real engine for this platform.
Future<GleanerServices> createServices(KeyValueStore store, {GleanerEngine? engine}) async {
  engine ??= await createAppEngine();
  final settings = SettingsController(store);
  final history = ReapHistory(store);
  final queue = ReapQueue(engine: engine, store: store);
  await settings.load();
  await history.load();
  await queue.load();
  return GleanerServices(
    engine: engine,
    settings: settings,
    queue: queue,
    history: history,
    exportSink: FileExportSink(settings),
  );
}
