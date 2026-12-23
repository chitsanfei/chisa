import 'package:chisa/app/app_bootstrap.dart';
import 'package:chisa/data/providers/hanime_providers.dart';
import 'package:chisa/domain/entities/film.dart';
import 'package:chisa/domain/entities/search.dart';
import 'package:chisa/domain/repositories/search_repository.dart';
import 'package:chisa/features/discover/application/hot_ranking_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('热门排行按观看次数查询并只取前 5 部', () async {
    final repository = _FakeSearchRepository(count: 7);
    final container = ProviderContainer(
      overrides: [
        appBootstrapProvider.overrideWith(_NoopBootstrap.new),
        searchRepositoryProvider.overrideWithValue(repository),
      ],
    );
    addTearDown(container.dispose);

    final films = await container.read(hotRankingProvider.future);

    expect(films.map((film) => film.id), [
      'hot-1',
      'hot-2',
      'hot-3',
      'hot-4',
      'hot-5',
    ]);
    final query = repository.queries.single;
    expect(query.sort, SearchSort.views);
    expect(query.page, 1);
    expect(query.keyword, isEmpty);
    expect(query.genre, isNull);
  });

  test('热门排行请求失败时静默返回空列表', () async {
    final repository = _FakeSearchRepository(count: 3)..failure = true;
    final container = ProviderContainer(
      overrides: [
        appBootstrapProvider.overrideWith(_NoopBootstrap.new),
        searchRepositoryProvider.overrideWithValue(repository),
      ],
    );
    addTearDown(container.dispose);

    final films = await container.read(hotRankingProvider.future);
    expect(films, isEmpty);
    expect(repository.queries, hasLength(1));
  });
}

class _NoopBootstrap extends AppBootstrap {
  @override
  Future<void> build() async {}
}

class _FakeSearchRepository implements SearchRepository {
  _FakeSearchRepository({required this.count});

  final int count;
  final List<SearchQuery> queries = [];
  bool failure = false;

  @override
  Future<SearchResult> search(SearchQuery query) async {
    queries.add(query);
    if (failure) throw StateError('network failed');
    return SearchResult(
      films: [
        for (var i = 1; i <= count; i++)
          Film(
            id: 'hot-$i',
            title: '熱門影片 $i',
            tags: const [],
            durationMinutes: 24,
            artworkSeed: i,
          ),
      ],
      query: query,
      hasMore: false,
    );
  }
}
