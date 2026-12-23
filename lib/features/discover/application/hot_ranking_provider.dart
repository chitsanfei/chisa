import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/app_bootstrap.dart';
import '../../../data/providers/hanime_providers.dart';
import '../../../domain/entities/film.dart';
import '../../../domain/entities/search.dart';

/// 热门排行：按观看次数排序取前 5 部；失败时静默返回空列表，不阻塞发现页。
final hotRankingProvider = FutureProvider<List<Film>>((ref) async {
  try {
    await ref.watch(appBootstrapProvider.future);
    final repository = ref.watch(searchRepositoryProvider);
    final result = await repository.search(
      const SearchQuery(sort: SearchSort.views, page: 1),
    );
    return result.films.take(5).toList(growable: false);
  } catch (_) {
    return const [];
  }
});
