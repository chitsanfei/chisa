import 'package:chisa/data/providers/hanime_providers.dart';
import 'package:chisa/data/remote/hanime_exception.dart';
import 'package:chisa/domain/entities/film.dart';
import 'package:chisa/domain/entities/search.dart';
import 'package:chisa/domain/repositories/search_repository.dart';
import 'package:chisa/features/discover/application/discover_search_notifier.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('搜索状态：关键词、分页合并、分类筛选与错误', () async {
    final repository = _FakeSearchRepository();
    final container = ProviderContainer(
      overrides: [searchRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);

    final notifier = container.read(discoverSearchProvider.notifier);
    expect(container.read(discoverSearchProvider).films, isEmpty);

    await notifier.updateKeyword('刻晴');
    var state = container.read(discoverSearchProvider);
    expect(state.query.keyword, '刻晴');
    expect(state.films.map((film) => film.id), ['1', '2']);
    expect(state.hasMore, isTrue);
    expect(state.loading, isFalse);

    await notifier.loadMore();
    state = container.read(discoverSearchProvider);
    expect(state.query.page, 2);
    expect(state.films.map((film) => film.id), ['1', '2', '3']);
    expect(state.hasMore, isFalse);

    await notifier.setGenre('3DCG');
    state = container.read(discoverSearchProvider);
    expect(state.query.genre, '3DCG');
    expect(state.query.keyword, '刻晴');
    expect(state.query.page, 1);
    expect(state.films.map((film) => film.id), ['1', '2']);

    repository.failure = const HanimeException(HanimeErrorCode.blocked);
    await notifier.refresh();
    state = container.read(discoverSearchProvider);
    expect(state.films, isEmpty);
    expect(
      state.error,
      isA<HanimeException>().having(
        (error) => error.code,
        'code',
        HanimeErrorCode.blocked,
      ),
    );
    expect(state.loading, isFalse);
  });
}

class _FakeSearchRepository implements SearchRepository {
  Object? failure;
  final List<SearchQuery> calls = [];

  @override
  Future<SearchResult> search(SearchQuery query) async {
    calls.add(query);
    final error = failure;
    if (error != null) throw error;

    final films = switch (query.page) {
      1 => [_film('1'), _film('2')],
      2 => [_film('2'), _film('3')],
      _ => <Film>[],
    };
    return SearchResult(films: films, query: query, hasMore: query.page == 1);
  }

  Film _film(String id) {
    return Film(
      id: id,
      title: '影片 $id',
      tags: const [],
      durationMinutes: 10,
      artworkSeed: 1,
    );
  }
}
