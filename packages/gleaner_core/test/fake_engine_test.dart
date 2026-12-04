import 'package:gleaner_core/gleaner_core.dart';
import 'package:gleaner_core/testing.dart';
import 'package:test/test.dart';

void main() {
  test('provides both channel tabs and an offline video summary', () async {
    final engine = FakeGleanerEngine(step: Duration.zero);
    const channel = 'https://www.youtube.com/@gleaner-example';
    final videos = (await engine.probe(channel) as CollectionProbe).page;
    final shorts = await engine.list(
      const ListRequest(channel, tab: CollectionTab.shorts),
    );
    expect(videos.availableTabs, {CollectionTab.videos, CollectionTab.shorts});
    expect(videos.entries.length + shorts.entries.length, 12);
    final video = videos.entries.first;
    final summary = engine.quickSummary(video.url);
    expect(summary?.id, video.id);
    expect(summary?.title, isEmpty);
    expect(summary?.thumbnailUrl, isNotNull);
    expect(engine.quickSummary(channel), isNull);
  });

  test('emits every reap stage and records the completed video', () async {
    final engine = FakeGleanerEngine(step: Duration.zero);
    final video = sampleReap().video;
    final events = await engine.reap(ReapRequest(video.url)).toList();
    expect(
      events.whereType<ReapProgress>().map((event) => event.stage),
      ReapStage.values,
    );
    final reap = (events.last as ReapDone).reap;
    expect(reap.comments.first.replies, isNotEmpty);
    final page = await engine.list(
      const ListRequest('https://www.youtube.com/@gleaner-example'),
    );
    expect(page.entries.map((entry) => entry.id), isNot(contains(video.id)));
  });

  test('delivers an injected error once and then updates normally', () async {
    const error = GleanerError(ErrorCode.rateLimited);
    final engine = FakeGleanerEngine(step: Duration.zero, nextError: error);
    await expectLater(
      engine.reap(ReapRequest(sampleReap().video.url)).toList(),
      throwsA(same(error)),
    );
    final events = await engine.update().toList();
    expect(events.first, isA<UpdateProgress>());
    expect((events.last as UpdateFinished).outcome, UpdateOutcome.upToDate);
  });
}
