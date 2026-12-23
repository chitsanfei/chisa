import '../../core/observability/error_reporter.dart';
import '../../domain/entities/film_detail.dart';
import '../../domain/repositories/detail_repository.dart';
import '../cache/response_cache.dart';
import '../remote/hanime_client.dart';
import '../remote/hanime_exception.dart';
import '../remote/hanime_parser.dart';

/// 详情 + 直链。
///
/// watch 页里的 `secure` 大约 6 小时过期。每次取详情都会检查签名：
/// 快过期/已过期就重新抓页面；重抓失败才退回旧详情（至少文字还能看）。
class HanimeDetailRepository implements DetailRepository {
  HanimeDetailRepository({
    required this.transport,
    required this.parser,
    required this.cache,
    this.cacheTtl = const Duration(hours: 6),
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final HanimeTransport transport;
  final HanimeParser parser;
  final ResponseCache cache;
  final DateTime Function() _clock;

  /// 超过这个时间的 watch HTML 不再复用。
  final Duration cacheTtl;

  final Map<String, Future<FilmDetail>> _inflight = {};

  String _keyFor(String videoId) {
    return 'watch:v${parser.selectors.version}:$videoId';
  }

  @override
  Future<FilmDetail> fetchDetail(String videoId, {bool refresh = false}) {
    final pending = _inflight[videoId];
    if (pending != null && !refresh) return pending;

    final future = _load(videoId, refresh: refresh);
    _inflight[videoId] = future;
    return future.whenComplete(() {
      if (identical(_inflight[videoId], future)) {
        _inflight.remove(videoId);
      }
    });
  }

  Future<FilmDetail> _load(String videoId, {required bool refresh}) async {
    final key = _keyFor(videoId);

    if (!refresh) {
      final cached = await cache.read(key, ttl: cacheTtl);
      if (cached != null) {
        try {
          final detail = parser.parseWatch(cached, videoId);
          if (!detail.hasExpiredSources(at: _clock())) {
            return detail;
          }
        } catch (_) {
          // 缓存页解析失败就当作没有缓存。
        }
      }
    }

    try {
      final source = await transport.get(
        parser.selectors.endpoints.watch,
        query: {'v': videoId},
      );
      final detail = parser.parseWatch(source, videoId);
      await cache.write(key, source);
      return detail;
    } catch (error, stack) {
      AppErrorReporter.instance.report(
        error,
        stack,
        category: error is HanimeException && error.code == HanimeErrorCode.parse
            ? ErrorCategory.parse
            : ErrorCategory.network,
        context: {'screen': 'detail', 'videoId': videoId},
      );
      final stale = await cache.readStale(key);
      if (stale != null) {
        try {
          return parser.parseWatch(stale, videoId);
        } catch (_) {
          // 旧页面同样解析失败时，保留原始错误。
        }
      }
      rethrow;
    }
  }
}
