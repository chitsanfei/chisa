class Comment {
  const Comment({
    required this.id,
    required this.author,
    required this.body,
    this.avatarUrl,
    this.timeLabel,
    this.likes = 0,
  });

  final String id;
  final String author;
  final String body;
  final String? avatarUrl;
  final String? timeLabel;
  final int likes;
}

class CommentPage {
  const CommentPage({
    required this.comments,
    required this.hasMore,
    required this.nextOffset,
  });

  final List<Comment> comments;
  final bool hasMore;
  final int nextOffset;

  static const empty = CommentPage(
    comments: <Comment>[],
    hasMore: false,
    nextOffset: 0,
  );
}
