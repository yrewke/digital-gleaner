// Manager smoke test: one real reap through the real app on a desktop,
// with the bundled yt-dlp, the real lifecycle and the real file sink.
// Needs network. Run on the laptop, not in CI:
//   flutter test integration_test/smoke_test.dart -d windows
// Override the video with --dart-define=SMOKE_URL=<link>.

import 'dart:convert';
import 'dart:io';

import 'package:digital_gleaner/main.dart';
import 'package:digital_gleaner/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gleaner_core/gleaner_core.dart';
import 'package:gleaner_ui/gleaner_ui.dart';
import 'package:integration_test/integration_test.dart';

const _url = String.fromEnvironment(
  'SMOKE_URL',
  defaultValue: 'https://www.youtube.com/watch?v=jNQXAC9IVRw',
);

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  WidgetController.hitTestWarningShouldBeFatal = true;

  testWidgets('real reap: paste, Light, result, export JSON, MD, CSV', (
    tester,
  ) async {
    final out = await Directory.systemTemp.createTemp('gleaner_smoke_');
    final services = await createServices(MemoryStore());
    await services.settings.update(
      services.settings.current.copyWith(saveFolder: out.path),
    );

    final status = await services.engine.status();
    // ignore: avoid_print
    print('SMOKE status: version=${status.version} '
        'jsRuntimeOk=${status.jsRuntimeOk} problem=${status.jsRuntimeProblem}');

    await tester.pumpWidget(DigitalGleanerApp(services: services));
    await _until(tester, () => find.byType(HomeScreen).evaluate().isNotEmpty);

    await tester.enterText(find.byType(TextField).first, _url);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    final probeStart = DateTime.now();
    final light = find.text(GStrings.ar['light_p']!);
    await _until(
      tester,
      () => find.byType(VideoScreen).evaluate().isNotEmpty,
      timeout: const Duration(minutes: 2),
    );
    // ignore: avoid_print
    print('SMOKE probe: ${DateTime.now().difference(probeStart).inSeconds}s');
    if (light.evaluate().isNotEmpty) {
      await tester.tap(light.first);
      await tester.pump();
    }

    final reapStart = DateTime.now();
    // On a small screen the button is below the window's edge.
    final reapButton = find.text(GStrings.ar['reap']!).last;
    await tester.ensureVisible(reapButton);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(reapButton);
    await _until(
      tester,
      () =>
          find.byType(ResultScreen).evaluate().isNotEmpty ||
          services.queue.current.items.any(
            (i) => i.status == QueueStatus.failed,
          ),
      timeout: const Duration(minutes: 5),
      onTick: () {
        final q = services.queue.current;
        final i = q.items.isEmpty ? null : q.items.single;
        // ignore: avoid_print
        print('SMOKE tick: lifecycle=${WidgetsBinding.instance.lifecycleState} '
            'held=${services.queue.isHeld} paused=${q.isPaused} '
            'status=${i?.status} stage=${i?.progress?.stage} '
            'done=${i?.progress?.done}/${i?.progress?.total}');
      },
    );
    final item = services.queue.current.items.single;
    // ignore: avoid_print
    print('SMOKE reap: ${DateTime.now().difference(reapStart).inSeconds}s '
        'status=${item.status} error=${item.error?.code} '
        'detail=${item.error?.detail}');
    expect(item.status, QueueStatus.done);
    final reap = item.reap!;
    // ignore: avoid_print
    print('SMOKE result: title="${reap.video.title}" '
        'transcripts=${reap.transcripts.map((t) => t.lang).toList()} '
        'comments=${reap.comments.length} of ${reap.video.commentCount}');

    await tester.tap(find.text(GStrings.ar['export']!).last);
    // Tap each tile until its file exists (tiles wait for the export isolate).
    for (final (label, ext) in [('JSON', 'json'), ('MD', 'md'), ('CSV', 'csv')]) {
      bool saved() => out.listSync().any((f) => f.path.endsWith('.$ext'));
      final end = DateTime.now().add(const Duration(seconds: 60));
      while (!saved()) {
        if (DateTime.now().isAfter(end)) throw TimeoutException('no .$ext file');
        if (find.text(label).evaluate().isNotEmpty) {
          await tester.tap(find.text(label).last, warnIfMissed: false);
        }
        await tester.pump(const Duration(milliseconds: 500));
      }
    }
    await tester.pump(const Duration(seconds: 1));

    final files = out.listSync().whereType<File>().toList();
    for (final file in files) {
      // ignore: avoid_print
      print('SMOKE file: ${file.uri.pathSegments.last} ${file.lengthSync()} B');
    }
    expect(files.map((f) => f.path.split('.').last).toSet(), {
      'json',
      'md',
      'csv',
    });
    final json = jsonDecode(
      files.firstWhere((f) => f.path.endsWith('.json')).readAsStringSync(),
    ) as Map<String, dynamic>;
    expect(json.keys.first, '_note_for_ai');
    // ignore: avoid_print
    print('SMOKE out: ${out.path}');
  });
}

Future<void> _until(
  WidgetTester tester,
  bool Function() done, {
  Duration timeout = const Duration(seconds: 30),
  void Function()? onTick,
}) async {
  final end = DateTime.now().add(timeout);
  var next = DateTime.now();
  while (!done()) {
    if (onTick != null && DateTime.now().isAfter(next)) {
      onTick();
      next = DateTime.now().add(const Duration(seconds: 15));
    }
    if (DateTime.now().isAfter(end)) {
      throw TimeoutException('condition not met in $timeout');
    }
    await tester.pump(const Duration(milliseconds: 200));
  }
}

class TimeoutException implements Exception {
  TimeoutException(this.message);
  final String message;
  @override
  String toString() => 'TimeoutException: $message';
}
