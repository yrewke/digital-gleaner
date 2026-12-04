import 'package:gleaner_core/gleaner_core.dart';
import 'package:test/test.dart';

void main() {
  test('normalizes roots, drops orphans and keeps source order', () {
    const flat = [
      Comment(id: 'reply-2', parentId: 'a', text: 'Earlier reply', likes: 3),
      Comment(id: 'stray', parentId: 'absent', text: ''),
      Comment(id: 'b', parentId: 'root', text: 'Before a'),
      Comment(id: 'a', parentId: '', text: 'After b', isPinned: true),
      Comment(id: 'reply-1', parentId: 'a', text: 'Later reply'),
      Comment(id: 'nested', parentId: 'reply-1', text: ''),
      Comment(id: 'c', text: 'After a'),
    ];
    final tree = buildCommentTree(flat, CommentLimits.full);
    expect(tree.map((comment) => comment.id), ['b', 'a', 'c']);
    expect(tree.map((comment) => comment.parentId), everyElement(isNull));
    expect(tree[1], isNot(same(flat[3])));
    expect(tree[1].isPinned, isTrue);
    expect(tree[1].replies.map((reply) => reply.id), ['reply-2', 'reply-1']);
    expect(tree[1].replies.first.likes, 3);
    expect(tree[1].replies.first.parentId, 'a');
    expect(tree[1].replies.last.replies, isEmpty);
  });

  test('applies limits for each preset', () {
    final flat = [
      for (var i = 0; i < 1001; i++) Comment(id: 'c$i', text: ''),
      for (final parentId in ['c0', 'c1'])
        for (var i = 0; i < 11; i++)
          Comment(id: '$parentId-r$i', parentId: parentId, text: ''),
    ];
    for (final (preset, roots, replies) in [
      (CommentPreset.none, 0, 0),
      (CommentPreset.light, 100, 0),
      (CommentPreset.standard, 1000, 10),
      (CommentPreset.full, 1001, 11),
    ]) {
      final tree = buildCommentTree(flat, preset.limits!);
      expect(tree, hasLength(roots), reason: preset.name);
      expect(
        tree.take(2).map((comment) => comment.replies.length),
        everyElement(replies),
        reason: preset.name,
      );
    }
  });
}
