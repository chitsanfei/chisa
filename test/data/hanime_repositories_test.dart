import 'package:chisa/core/observability/error_reporter.dart';
import 'package:chisa/data/cache/response_cache.dart';
import 'package:chisa/data/remote/hanime_client.dart';
import 'package:chisa/data/remote/hanime_exception.dart';
import 'package:chisa/data/remote/hanime_parser.dart';
import 'package:chisa/data/repositories/hanime_comment_repository.dart';
import 'package:chisa/data/repositories/hanime_detail_repository.dart';
import 'package:chisa/data/repositories/hanime_home_repository.dart';
import 'package:chisa/data/repositories/hanime_search_repository.dart';
import 'package:chisa/domain/entities/search.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/test_fixtures.dart';

void main() {
  final parser = HanimeParser(loadTestSelectors());

  late DateTime now;
  late ResponseCache cache;

  setUp(() {
    now = DateTime.utc(2026, 12, 6, 10);
    cache = ResponseCache(
      directoryResolver: () async => null,
      clock: () => now,
    );
  });

  test('首页仓库缓存 10 分钟；过期且网络失败时回退旧缓存', () async {
    final transport = _FakeTransport(fixture('home.html'));
    final repository = HanimeHomeRepository(
      transport: transport,
      parser: parser,
      cache: cache,
    );

    final first = await repository.fetchHome();
    expect(first.featured.id, '409627');
    expect(transport.calls, 1);

    final second = await repository.fetchHome();
    expect(second.featured.id, '409627');
    expect(transport.calls, 1);

    now = now.add(const Duration(minutes: 11));
    transport.error = const HanimeException(HanimeErrorCode.offline);

    final stale = await repository.fetchHome();
    expect(stale.featured.id, '409627');
    expect(stale.sections, hasLength(2));
    expect(transport.calls, 2);
  });

  test('搜索仓库按关键词/分类/排序/页码构造请求', () async {
    final transport = _FakeTransport(fixture('search.html'));
    final repository = HanimeSearchRepository(
      transport: transport,
      parser: parser,
      cache: cache,
    );

    const query = SearchQuery(
      keyword: ' 刻晴 ',
      genre: '3DCG',
      sort: SearchSort.views,
      page: 2,
    );
    final result = await repository.search(query);

    expect(result.films, hasLength(2));
    expect(transport.lastPath, '/search');
    expect(transport.lastQuery, {
      'query': '刻晴',
      'genre': '3DCG',
      'sort': '觀看次數',
      'page': '2',
    });
  });

  test('详情仓库在直链过期后自动重抓；refresh 强制刷新', () async {
    final transport = _FakeTransport(fixture('watch.html'));
    final repository = HanimeDetailRepository(
      transport: transport,
      parser: parser,
      cache: cache,
      clock: () => now,
    );

    final first = await repository.fetchDetail('409627');
    expect(first.sources, hasLength(4));
    expect(transport.calls, 1);

    final cached = await repository.fetchDetail('409627');
    expect(cached.film.title, first.film.title);
    expect(transport.calls, 1);

    // 越过签名过期时间：即使有 HTML 缓存也要重新抓 watch 页。
    now = DateTime.utc(2026, 12, 6, 15);
    await repository.fetchDetail('409627');
    expect(transport.calls, 2);

    await repository.fetchDetail('409627', refresh: true);
    expect(transport.calls, 3);
  });

  test('详情重抓失败时退回旧详情，不让整页崩掉', () async {
    final transport = _FakeTransport(fixture('watch.html'));
    final repository = HanimeDetailRepository(
      transport: transport,
      parser: parser,
      cache: cache,
      clock: () => now,
    );

    await repository.fetchDetail('409627');
    expect(transport.calls, 1);

    now = DateTime.utc(2026, 12, 6, 15);
    transport.error = const HanimeException(HanimeErrorCode.offline);

    final detail = await repository.fetchDetail('409627');
    expect(detail.film.title, contains('Kikukawa Shizuka'));
    expect(detail.sources, hasLength(4));
    expect(transport.calls, 2);
  });

  test('评论仓库使用 AJAX 请求并传 offset', () async {
    final transport = _FakeTransport(fixture('comments.json'));
    final repository = HanimeCommentRepository(
      transport: transport,
      parser: parser,
      cache: cache,
    );

    final first = await repository.fetchComments('409627');
    expect(first.comments, hasLength(2));
    expect(transport.lastPath, '/loadComment');
    expect(transport.lastQuery, {
      'id': '409627',
      'type': 'video',
      'offset': '0',
    });
    expect(transport.lastAjax, isTrue);

    transport.body = fixture('comments_more.json');
    final more = await repository.fetchComments('409627', offset: 7);
    expect(more.comments.single.author, '路人甲');
    expect(transport.lastQuery?['offset'], '7');
  });

  test('网络失败通过统一入口按 network 分类上报', () async {
    final capture = _CaptureReporter();
    AppErrorReporter.instance = capture;
    addTearDown(() => AppErrorReporter.instance = const NoopErrorReporter());

    final transport = _FakeTransport('')
      ..error = const HanimeException(HanimeErrorCode.offline);
    final repository = HanimeHomeRepository(
      transport: transport,
      parser: parser,
      cache: cache,
    );

    await expectLater(repository.fetchHome(), throwsA(isA<HanimeException>()));
    expect(capture.categories, [ErrorCategory.network]);
    expect(capture.contexts.single?['screen'], 'home');
  });
}

class _CaptureReporter implements ErrorReporter {
  final List<ErrorCategory> categories = [];
  final List<Map<String, Object?>?> contexts = [];

  @override
  Future<void> report(
    Object error,
    StackTrace stack, {
    required ErrorCategory category,
    Map<String, Object?>? context,
  }) async {
    categories.add(category);
    contexts.add(context);
  }
}

class _FakeTransport implements HanimeTransport {
  _FakeTransport(this.body);

  String body;
  Object? error;

  int calls = 0;
  String? lastPath;
  Map<String, String>? lastQuery;
  bool? lastAjax;

  @override
  Future<String> get(
    String path, {
    Map<String, String>? query,
    bool ajax = false,
  }) async {
    calls++;
    lastPath = path;
    lastQuery = query;
    lastAjax = ajax;

    final failure = error;
    if (failure != null) throw failure;
    return body;
  }
}
