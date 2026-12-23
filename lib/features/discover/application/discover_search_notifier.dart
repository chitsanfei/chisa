import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/app_bootstrap.dart';
import '../../../data/providers/hanime_providers.dart';
import '../../../domain/entities/film.dart';
import '../../../domain/entities/search.dart';

class DiscoverSearchState {
  const DiscoverSearchState({
    required this.query,
    this.films = const [],
    this.loading = false,
    this.loadingMore = false,
    this.hasMore = false,
    this.error,
  });

  factory DiscoverSearchState.initial() {
    return const DiscoverSearchState(query: SearchQuery());
  }

  final SearchQuery query;
  final List<Film> films;
  final bool loading;
  final bool loadingMore;
  final bool hasMore;
  final Object? error;

  DiscoverSearchState copyWith({
    SearchQuery? query,
    List<Film>? films,
    bool? loading,
    bool? loadingMore,
    bool? hasMore,
    Object? error,
    bool clearError = false,
  }) {
    return DiscoverSearchState(
      query: query ?? this.query,
      films: films ?? this.films,
      loading: loading ?? this.loading,
      loadingMore: loadingMore ?? this.loadingMore,
      hasMore: hasMore ?? this.hasMore,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

/// 发现页的搜索状态。请求带 token，输入变化时旧响应不会覆盖新结果。
class DiscoverSearchNotifier extends Notifier<DiscoverSearchState> {
  int _token = 0;

  @override
  DiscoverSearchState build() => DiscoverSearchState.initial();

  Future<void> refresh() {
    return _run(state.query.copyWith(page: 1));
  }

  Future<void> retry() => refresh();

  Future<void> updateKeyword(String keyword) {
    return _run(state.query.copyWith(keyword: keyword, page: 1));
  }

  Future<void> setGenre(String? genre) {
    return _run(
      state.query.copyWith(genre: genre, page: 1, clearGenre: genre == null),
    );
  }

  Future<void> setSort(SearchSort? sort) {
    return _run(
      state.query.copyWith(sort: sort, page: 1, clearSort: sort == null),
    );
  }

  Future<void> loadMore() async {
    if (state.loading || state.loadingMore || !state.hasMore) return;

    final token = ++_token;
    final nextQuery = state.query.copyWith(page: state.query.page + 1);
    state = state.copyWith(loadingMore: true, clearError: true);

    try {
      await ref.read(appBootstrapProvider.future);
      final result = await ref.read(searchRepositoryProvider).search(nextQuery);
      if (token != _token) return;

      state = state.copyWith(
        query: nextQuery,
        films: _merge(state.films, result.films),
        loadingMore: false,
        hasMore: result.hasMore,
      );
    } catch (error) {
      if (token != _token) return;
      state = state.copyWith(loadingMore: false, error: error);
    }
  }

  Future<void> _run(SearchQuery query) async {
    final token = ++_token;
    state = state.copyWith(
      query: query,
      films: const [],
      loading: true,
      loadingMore: false,
      hasMore: false,
      clearError: true,
    );

    try {
      await ref.read(appBootstrapProvider.future);
      final result = await ref.read(searchRepositoryProvider).search(query);
      if (token != _token) return;

      state = state.copyWith(
        films: result.films,
        loading: false,
        hasMore: result.hasMore,
      );
    } catch (error) {
      if (token != _token) return;
      state = state.copyWith(loading: false, error: error);
    }
  }

  List<Film> _merge(List<Film> existing, List<Film> incoming) {
    final seen = existing.map((film) => film.id).toSet();
    return [
      ...existing,
      for (final film in incoming)
        if (seen.add(film.id)) film,
    ];
  }
}

final discoverSearchProvider =
    NotifierProvider<DiscoverSearchNotifier, DiscoverSearchState>(
      DiscoverSearchNotifier.new,
    );
