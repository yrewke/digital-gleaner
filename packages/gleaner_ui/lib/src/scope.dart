import 'package:flutter/widgets.dart';
import 'package:gleaner_core/gleaner_core.dart';

abstract interface class ExportSink {
  Future<String> save(String fileName, List<int> bytes);
  Future<void> copyText(String text);
}

class GleanerServices {
  const GleanerServices({
    required this.engine,
    required this.settings,
    required this.queue,
    required this.history,
    required this.exportSink,
  });

  final GleanerEngine engine;
  final SettingsController settings;
  final ReapQueue queue;
  final ReapHistory history;
  final ExportSink exportSink;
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
