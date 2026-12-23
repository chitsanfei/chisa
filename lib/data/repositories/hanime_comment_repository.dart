import '../../core/observability/error_reporter.dart';
import '../../domain/entities/comment.dart';
import '../../domain/repositories/comment_repository.dart';
import '../cache/response_cache.dart';
import '../remote/hanime_client.dart';
import '../remote/hanime_exception.dart';
import '../remote/hanime_parser.dart';

/// 只读评论。缓存 2 分钟；第一页的 `comments` 和后续页的 `items_html` 都是 HTML 片段。
class HanimeCommentRepository implements CommentRepository {
  HanimeCommentRepository({
    required this.transport,
    required this.parser,
    required this.cache,
    this.ttl = const Duration(minutes: 2),
  });

  final HanimeTransport transport;
  final HanimeParser parser;
  final ResponseCache cache;
  final Duration ttl;

  String _keyFor(String videoId, int offset) {
    return 'comments:v${parser.selectors.version}:$videoId:$offset';
  }

  @override
  Future<CommentPage> fetchComments(String videoId, {int offset = 0}) async {
    final key = _keyFor(videoId, offset);

    try {
      final source = await cache.obtain(
        key,
        ttl: ttl,
        fetch: () => transport.get(
          parser.selectors.endpoints.comments,
          query: {'id': videoId, 'type': 'video', 'offset': '$offset'},
          ajax: true,
        ),
      );
      return parser.parseComments(source, offset: offset);
    } catch (error, stack) {
      AppErrorReporter.instance.report(
        error,
        stack,
        category: error is HanimeException && error.code == HanimeErrorCode.parse
            ? ErrorCategory.parse
            : ErrorCategory.network,
        context: {'screen': 'comments', 'videoId': videoId, 'offset': offset},
      );
      final stale = await cache.readStale(key);
      if (stale != null) {
        try {
          return parser.parseComments(stale, offset: offset);
        } catch (_) {
          // 旧内容同样解析失败时，保留原始错误。
        }
      }
      rethrow;
    }
  }
}
