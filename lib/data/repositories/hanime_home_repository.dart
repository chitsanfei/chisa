import '../../core/observability/error_reporter.dart';
import '../../domain/entities/home_feed.dart';
import '../../domain/repositories/home_repository.dart';
import '../cache/response_cache.dart';
import '../remote/hanime_client.dart';
import '../remote/hanime_exception.dart';
import '../remote/hanime_parser.dart';

/// 首页泳道。缓存 10 分钟；网络失败时先用旧缓存。
class HanimeHomeRepository implements HomeRepository {
  HanimeHomeRepository({
    required this.transport,
    required this.parser,
    required this.cache,
    this.ttl = const Duration(minutes: 10),
  });

  final HanimeTransport transport;
  final HanimeParser parser;
  final ResponseCache cache;
  final Duration ttl;

  String get _key => 'home:v${parser.selectors.version}';

  @override
  Future<HomeFeed> fetchHome() async {
    try {
      final source = await cache.obtain(
        _key,
        ttl: ttl,
        fetch: () => transport.get('/'),
      );
      return parser.parseHome(source);
    } catch (error, stack) {
      AppErrorReporter.instance.report(
        error,
        stack,
        category: error is HanimeException && error.code == HanimeErrorCode.parse
            ? ErrorCategory.parse
            : ErrorCategory.network,
        context: {'screen': 'home'},
      );
      final stale = await cache.readStale(_key);
      if (stale != null) {
        try {
          return parser.parseHome(stale);
        } catch (_) {
          // 旧页面同样解析失败时，保留原始错误。
        }
      }
      rethrow;
    }
  }
}
