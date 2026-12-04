import 'package:flutter_test/flutter_test.dart';
import 'package:gleaner_core/gleaner_core.dart';
import 'package:gleaner_engine/src/progress.dart';

void main() {
  test('comment page lines give done and capped total', () {
    final p = commentProgress('[youtube] Downloading comment API JSON page 3 (40/~10642675)', wanted: 100)!;
    expect(p.stage, ReapStage.comments);
    expect((p.done, p.total), (40, 100));
    final small = commentProgress('[youtube] Downloading comment API JSON page 2 (20/~35)', wanted: 100)!;
    expect(small.total, 35);
    expect(commentProgress('[youtube] Downloading comment API JSON page 2 (20/~35)')!.total, 35);
  });

  test('final count line and unrelated lines', () {
    final p = commentProgress('[youtube] Extracted 100 comments')!;
    expect((p.done, p.total), (100, 100));
    expect(commentProgress('[info] Writing video metadata as JSON to: r.info.json'), isNull);
  });

  test('platform comment total from page lines only', () {
    expect(platformCommentTotal('[youtube] Downloading comment API JSON page 3 (40/~10642675)'), 10642675);
    expect(platformCommentTotal('[youtube] Extracted 100 comments'), isNull);
  });
}
