import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/app_bootstrap.dart';
import '../../domain/entities/home_feed.dart';
import '../../domain/entities/watch_history_entry.dart';
import '../../domain/repositories/home_repository.dart';
import '../remote/hanime_selectors.dart';
import '../repositories/hanime_home_repository.dart';
import '../repositories/mock_home_repository.dart';
import 'hanime_providers.dart';
import 'history_providers.dart';
import 'retry_policy.dart';

/// 首页「继续观看」最多展示的历史条数。
const int continueWatchingLimit = 6;

/// 首页标签漫游：优先读站点选择器配置；未 preload（如 Widget 测试）时用内置兜底。
final homeTagRoamingProvider = Provider<List<String>>((ref) {
  try {
    return HanimeSelectors.current.home.tagRoaming;
  } on StateError {
    return defaultHomeTagRoaming;
  }
});

/// 生产环境走 hanime1；UI 只依赖 [HomeRepository]。
final homeRepositoryProvider = Provider<HomeRepository>((ref) {
  return HanimeHomeRepository(
    transport: ref.watch(hanimeTransportProvider),
    parser: ref.watch(hanimeParserProvider),
    cache: ref.watch(responseCacheProvider),
  );
});

/// 测试和离线演示用；在 ProviderScope 里 override 即可。
final mockHomeRepositoryProvider = Provider<HomeRepository>(
  (ref) => const MockHomeRepository(),
);

final homeFeedProvider = FutureProvider<HomeFeed>((ref) async {
  // 选择器尚未就绪时保持加载态（首页骨架），不提前发请求。
  await ref.watch(appBootstrapProvider.future);
  return ref.watch(homeRepositoryProvider).fetchHome();
}, retry: noAutoRetry);

/// 站点首页 + 本地未看完历史的组装结果。
final homeFeedWithHistoryProvider = FutureProvider<HomeFeed>((ref) async {
  final feed = await ref.watch(homeFeedProvider.future);
  final history = await ref.watch(historyProvider.future);
  return mergeContinueWatching(feed, history);
}, retry: noAutoRetry);

/// 把最近未看完的历史插到首页最前，最多 [limit] 条。
///
/// 仓库返回的泳道以站点为准；即使站点自带「继续观看」也一律替换成本地历史，
/// 避免展示过期的服务端进度。历史列表本身按最近观看排序，这里保持原顺序。
HomeFeed mergeContinueWatching(
  HomeFeed feed,
  List<WatchHistoryEntry> history, {
  int limit = continueWatchingLimit,
}) {
  final entries = <WatchHistoryEntry>[];
  final seen = <String>{};
  for (final entry in history) {
    if (entry.isFinished || entry.position <= Duration.zero) continue;
    if (!seen.add(entry.id)) continue;
    entries.add(entry);
    if (entries.length >= limit) break;
  }

  return HomeFeed(
    featured: feed.featured,
    sections: [
      if (entries.isNotEmpty)
        HomeSection(
          title: '继续观看',
          kind: HomeSectionKind.continueWatching,
          films: [
            for (final entry in entries)
              entry.film.withProgress(entry.progress),
          ],
        ),
      for (final section in feed.sections)
        if (section.kind != HomeSectionKind.continueWatching) section,
    ],
  );
}
