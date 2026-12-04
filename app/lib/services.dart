import 'package:gleaner_core/gleaner_core.dart';
import 'package:gleaner_core/testing.dart';
import 'package:gleaner_ui/gleaner_ui.dart';

import 'file_export_sink.dart';

Future<GleanerServices> createServices(KeyValueStore store) async {
  final engine = FakeGleanerEngine(); // TODO(engine): swap for the real engine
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
