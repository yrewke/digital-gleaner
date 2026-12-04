import 'package:gleaner_core/gleaner_core.dart';
import 'package:test/test.dart';

HistoryEntry _entry(int id) => HistoryEntry(
  VideoSummary(
    id: '$id',
    url: 'https://example.com/videos/$id',
    platform: 'example',
    title: 'Video $id',
    duration: const Duration(microseconds: 1500001),
    commentCount: id,
  ),
  DateTime.utc(2026, 12, 4).add(Duration(minutes: id)),
  ['exports/$id.json'],
);

void main() {
  test('history is newest first, capped at 200 and persistent', () async {
    final store = MemoryStore();
    final history = ReapHistory(store);
    for (var i = 200; i >= 0; i--) {
      await history.add(_entry(i));
    }
    await history.add(_entry(201));
    expect(history.entries.map((entry) => entry.videoSummary.id), [
      for (var i = 201; i >= 2; i--) '$i',
    ]);
    expect(history.contains('201'), isTrue);
    expect(history.contains('2'), isTrue);
    expect(history.contains('1'), isFalse);
    expect(await store.read('history.v1'), isNotNull);

    final restored = ReapHistory(store);
    await restored.load();
    expect(restored.entries.length, 200);
    expect(restored.contains('2'), isTrue);
    expect(restored.entries.first.videoSummary.id, '201');
    expect(restored.entries.first.videoSummary.commentCount, 201);
    expect(
      restored.entries.first.videoSummary.duration,
      const Duration(microseconds: 1500001),
    );
    expect(restored.entries.first.reapedAt, _entry(201).reapedAt);
    expect(restored.entries.first.savedPaths, ['exports/201.json']);
  });
}
