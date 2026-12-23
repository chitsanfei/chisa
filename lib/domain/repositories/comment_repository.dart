import '../entities/comment.dart';

abstract interface class CommentRepository {
  Future<CommentPage> fetchComments(String videoId, {int offset = 0});
}
