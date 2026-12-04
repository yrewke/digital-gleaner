// Manager integration test: the main V1 path through the real app shell,
// routes, screens, queue and exporter, with the fake engine and memory store.
// Paste a link, open the video page, reap, see the result, check the queue,
// export JSON and check the pack.

import 'dart:convert';

import 'package:digital_gleaner/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gleaner_core/gleaner_core.dart';
import 'package:gleaner_core/testing.dart';
import 'package:gleaner_ui/gleaner_ui.dart';

const _videoUrl = 'https://www.youtube.com/watch?v=gleaner0001';

class _Sink implements ExportSink {
  final saves = <String, List<int>>{};
  final copies = <String>[];

  @override
  Future<String> save(String fileName, List<int> bytes) async {
    saves[fileName] = bytes;
    return '/exports/$fileName';
  }

  @override
  Future<void> copyText(String text) async => copies.add(text);
}

Future<(GleanerServices, _Sink)> _services() async {
  final store = MemoryStore();
  final engine = FakeGleanerEngine(step: Duration.zero);
  final settings = SettingsController(store);
  final history = ReapHistory(store);
  final queue = ReapQueue(engine: engine, store: store);
  await settings.load();
  await history.load();
  await queue.load();
  final sink = _Sink();
  return (
    GleanerServices(
      engine: engine,
      settings: settings,
      queue: queue,
      history: history,
      exportSink: sink,
    ),
    sink,
  );
}

void main() {
  testWidgets('paste, reap, result, export JSON', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 760));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final (services, sink) = await _services();
    final wakelock = <bool>[];
    // The platform reports "resumed" when the window shows; tests start with none.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);

    await tester.pumpWidget(
      DigitalGleanerApp(
        services: services,
        setWakelock: ({required bool enable}) async => wakelock.add(enable),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);

    // Paste a link and submit it.
    await tester.enterText(find.byType(TextField).first, _videoUrl);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.byType(VideoScreen), findsOneWidget);

    // Reap with the default settings (Standard comments, orig + en).
    await tester.tap(find.text(GStrings.ar['reap']!).last);
    await tester.pumpAndSettle();

    // The queue ran exactly one reap and the result screen opened.
    expect(find.byType(ResultScreen), findsOneWidget);
    final snapshot = services.queue.current;
    expect(snapshot.counts[QueueStatus.done], 1);
    final reap = snapshot.items.single.reap!;
    expect(reap.request.transcriptLangs, ReapSettings.defaultTranscriptLangs);
    expect(reap.request.preset, CommentPreset.standard);

    // The screen was kept awake while reaping and released afterwards.
    expect(wakelock, isNotEmpty);
    expect(wakelock.first, isTrue);
    expect(wakelock.last, isFalse);

    // Export JSON through the export sheet.
    await tester.tap(find.text(GStrings.ar['export']!).last);
    await tester.pumpAndSettle(); // builds the sheet, which starts the isolate
    await tester.runAsync(() => Future<void>.delayed(const Duration(seconds: 1)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('JSON').last);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await tester.pumpAndSettle();

    expect(sink.saves, hasLength(1));
    final name = sink.saves.keys.single;
    expect(name, endsWith('[${reap.video.id}].json'));
    final json = jsonDecode(utf8.decode(sink.saves.values.single))
        as Map<String, dynamic>;
    expect(json.keys.first, '_note_for_ai');
    final video = (json['videos'] as List).single as Map<String, dynamic>;
    expect(video['id'], reap.video.id);
    expect(
      (video['options'] as Map<String, dynamic>)['transcript_langs'],
      ['orig', 'en'],
    );

    // The export is recorded in history with its path.
    expect(services.history.entries.first.videoSummary.id, reap.video.id);
    expect(services.history.entries.first.savedPaths, contains('/exports/$name'));
  });

  testWidgets('leaving the app holds the queue; coming back releases it', (
    tester,
  ) async {
    final (services, _) = await _services();
    await tester.pumpWidget(
      DigitalGleanerApp(
        services: services,
        setWakelock: ({required bool enable}) async {},
      ),
    );
    await tester.pumpAndSettle();

    // Real order on Android: resumed, inactive, hidden, paused, and back.
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pump();
    expect(services.queue.isHeld, isTrue);

    for (final state in [AppLifecycleState.hidden, AppLifecycleState.inactive]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pump();
    expect(services.queue.isHeld, isTrue);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(services.queue.isHeld, isFalse);
  });
}
