import 'package:chisa/app/chisa_app.dart';
import 'package:chisa/app/router.dart';
import 'package:chisa/core/settings/tag_subscriptions.dart';
import 'package:chisa/data/providers/favorite_providers.dart';
import 'package:chisa/data/providers/hanime_providers.dart';
import 'package:chisa/data/providers/home_providers.dart';
import 'package:chisa/data/providers/storage_providers.dart';
import 'package:chisa/data/repositories/local_favorite_repository.dart';
import 'package:chisa/data/repositories/mock_home_repository.dart';
import 'package:chisa/domain/entities/comment.dart';
import 'package:chisa/domain/entities/film.dart';
import 'package:chisa/domain/entities/film_detail.dart';
import 'package:chisa/domain/entities/search.dart';
import 'package:chisa/domain/repositories/comment_repository.dart';
import 'package:chisa/domain/repositories/detail_repository.dart';
import 'package:chisa/domain/repositories/search_repository.dart';
import 'package:chisa/features/age_gate/age_gate_controller.dart';
import 'package:chisa/features/discover/presentation/discover_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/memory_key_value_store.dart';

void main() {
  testWidgets('详情页标签可订阅，点击进入发现页并按关键词过滤', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    appRouter.go('/');

    final store = MemoryKeyValueStore({ageGateStorageKey: 'true'});
    final search = _FakeSearchRepository();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          keyValueStoreProvider.overrideWithValue(store),
          homeRepositoryProvider.overrideWithValue(const MockHomeRepository()),
          searchRepositoryProvider.overrideWithValue(search),
          detailRepositoryProvider.overrideWithValue(_FakeDetailRepository()),
          commentRepositoryProvider.overrideWithValue(_FakeCommentRepository()),
          favoriteRepositoryProvider.overrideWithValue(
            LocalFavoriteRepository(store: MemoryKeyValueStore()),
          ),
        ],
        child: const ChisaApp(),
      ),
    );
    await tester.pumpAndSettle();

    appRouter.push('/watch/A80');
    await tester.pumpAndSettle();
    expect(find.text('# 科幻'), findsOneWidget);

    // 铃铛按钮切换订阅，不离开详情页。
    await tester.tap(find.byIcon(Icons.notifications_none_rounded).first);
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.notifications_active_rounded), findsOneWidget);
    expect(store.values[tagSubscriptionsStorageKey], contains('科幻'));

    // 点击标签本身 → 发现页带 keyword 过滤。
    await tester.tap(find.text('# 科幻'));
    await tester.pumpAndSettle();

    expect(find.byType(DiscoverPage), findsOneWidget);
    expect(search.queries.last.keyword, '科幻');
    expect(find.text('“科幻”'), findsOneWidget);
    expect(find.text('筛选影片'), findsOneWidget);
  });
}

class _FakeSearchRepository implements SearchRepository {
  final List<SearchQuery> queries = [];

  @override
  Future<SearchResult> search(SearchQuery query) async {
    queries.add(query);
    return SearchResult(
      films: const [
        Film(
          id: 'filtered',
          title: '筛选影片',
          tags: ['科幻'],
          durationMinutes: 12,
          artworkSeed: 3,
        ),
      ],
      query: query,
      hasMore: false,
    );
  }
}

class _FakeDetailRepository implements DetailRepository {
  @override
  Future<FilmDetail> fetchDetail(String videoId, {bool refresh = false}) async {
    return FilmDetail(
      film: Film(
        id: videoId,
        title: '详情标题 $videoId',
        tags: const ['科幻', '剧情'],
        durationMinutes: 12,
        artworkSeed: 1,
      ),
      description: '简介文本',
    );
  }
}

class _FakeCommentRepository implements CommentRepository {
  @override
  Future<CommentPage> fetchComments(String videoId, {int offset = 0}) async {
    return CommentPage.empty;
  }
}
