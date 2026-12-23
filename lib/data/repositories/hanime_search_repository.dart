import '../../core/observability/error_reporter.dart';
import '../../domain/entities/search.dart';
import '../../domain/repositories/search_repository.dart';
import '../cache/response_cache.dart';
import '../remote/hanime_client.dart';
import '../remote/hanime_exception.dart';
import '../remote/hanime_parser.dart';

/// 搜索列表。缓存 5 分钟，按关键词/分类/排序/页码分 key。
class HanimeSearchRepository implements SearchRepository {
  HanimeSearchRepository({
    required this.transport,
    required this.parser,
    required this.cache,
    this.ttl = const Duration(minutes: 5),
  });

  final HanimeTransport transport;
  final HanimeParser parser;
  final ResponseCache cache;
  final Duration ttl;

  String _keyFor(SearchQuery query) {
    final version = parser.selectors.version;
    return 'search:v$version:${query.cacheKey}:p${query.page}';
  }

  @override
  Future<SearchResult> search(SearchQuery query) async {
    final key = _keyFor(query);
    try {
      final source = await cache.obtain(
        key,
        ttl: ttl,
        fetch: () => transport.get(
          parser.selectors.endpoints.search,
          query: query.toQueryParameters(),
        ),
      );
      return parser.parseSearch(source, query);
    } catch (error, stack) {
      AppErrorReporter.instance.report(
        error,
        stack,
        category: error is HanimeException && error.code == HanimeErrorCode.parse
            ? ErrorCategory.parse
            : ErrorCategory.network,
        context: {'screen': 'search', 'page': query.page},
      );
      final stale = await cache.readStale(key);
      if (stale != null) {
        try {
          return parser.parseSearch(stale, query);
        } catch (_) {
          // 旧页面同样解析失败时，保留原始错误。
        }
      }
      rethrow;
    }
  }
}
