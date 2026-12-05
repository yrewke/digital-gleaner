import 'models.dart';

/// Builds a comment tree from flat comments using the requested limits.
List<Comment> buildCommentTree(List<Comment> flat, CommentLimits limits) {
  if (limits.isNone) return [];

  final roots = <Comment>[];
  final repliesByParent = <String, List<Comment>>{};
  for (final comment in flat) {
    final parentId = comment.parentId;
    if (parentId == null || parentId == '' || parentId == 'root') {
      if (limits.top == null || roots.length < limits.top!) {
        roots.add(comment);
      }
    } else {
      final replies = repliesByParent.putIfAbsent(parentId, () => []);
      if (limits.repliesPer == null || replies.length < limits.repliesPer!) {
        replies.add(_copy(comment, parentId: parentId));
      }
    }
  }
  return [
    for (final root in roots)
      _copy(root, replies: repliesByParent[root.id] ?? const []),
  ];
}

Comment _copy(
  Comment comment, {
  String? parentId,
  List<Comment> replies = const [],
}) => Comment(
  id: comment.id,
  parentId: parentId,
  text: comment.text,
  author: comment.author,
  authorId: comment.authorId,
  likes: comment.likes,
  timestamp: comment.timestamp,
  isPinned: comment.isPinned,
  isByUploader: comment.isByUploader,
  replies: replies,
);
