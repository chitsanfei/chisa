import 'dart:convert';

import '../../domain/entities/film.dart';
import '../../domain/entities/home_feed.dart';
import '../../domain/entities/watch_history_entry.dart';

/// 桌面小组件里的一条「继续观看」。
class HomeWidgetContinueItem {
  const HomeWidgetContinueItem({
    required this.id,
    required this.title,
    required this.progress,
    required this.positionSeconds,
  });

  final String id;
  final String title;

  /// 0..1。
  final double progress;
  final int positionSeconds;

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'progress': progress,
    'positionSeconds': positionSeconds,
  };

  static HomeWidgetContinueItem? fromJson(Object? value) {
    if (value is! Map) return null;
    final id = value['id'];
    final title = value['title'];
    if (id is! String || id.isEmpty || title is! String || title.isEmpty) {
      return null;
    }
    final rawProgress = value['progress'];
    var progress = rawProgress is num ? rawProgress.toDouble() : 0.0;
    if (progress.isNaN || progress.isInfinite) progress = 0.0;
    progress = progress.clamp(0.0, 1.0);
    final rawPosition = value['positionSeconds'];
    final position = rawPosition is num ? rawPosition.toInt() : 0;
    return HomeWidgetContinueItem(
      id: id,
      title: title,
      progress: progress,
      positionSeconds: position < 0 ? 0 : position,
    );
  }
}

/// 桌面小组件里的一条「最近更新」。
class HomeWidgetRecentItem {
  const HomeWidgetRecentItem({required this.id, required this.title});

  final String id;
  final String title;

  Map<String, Object?> toJson() => {'id': id, 'title': title};

  static HomeWidgetRecentItem? fromJson(Object? value) {
    if (value is! Map) return null;
    final id = value['id'];
    final title = value['title'];
    if (id is! String || id.isEmpty || title is! String || title.isEmpty) {
      return null;
    }
    return HomeWidgetRecentItem(id: id, title: title);
  }
}

/// 写入 Android 桌面小组件的数据快照（JSON 结构由原生侧解析）。
class HomeWidgetSnapshot {
  const HomeWidgetSnapshot({
    required this.continueWatching,
    required this.recentUpdates,
    required this.generatedAtMs,
  });

  final List<HomeWidgetContinueItem> continueWatching;
  final List<HomeWidgetRecentItem> recentUpdates;
  final int generatedAtMs;

  Map<String, Object?> toJson() => {
    'generatedAtMs': generatedAtMs,
    'continueWatching': [
      for (final item in continueWatching) item.toJson(),
    ],
    'recentUpdates': [for (final item in recentUpdates) item.toJson()],
  };

  static HomeWidgetSnapshot? fromJsonString(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      return fromJson(jsonDecode(raw));
    } catch (_) {
      return null;
    }
  }

  static HomeWidgetSnapshot? fromJson(Object? value) {
    if (value is! Map) return null;
    final continueList = <HomeWidgetContinueItem>[];
    final rawContinue = value['continueWatching'];
    if (rawContinue is List) {
      for (final item in rawContinue) {
        final parsed = HomeWidgetContinueItem.fromJson(item);
        if (parsed != null) continueList.add(parsed);
      }
    }
    final recentList = <HomeWidgetRecentItem>[];
    final rawRecent = value['recentUpdates'];
    if (rawRecent is List) {
      for (final item in rawRecent) {
        final parsed = HomeWidgetRecentItem.fromJson(item);
        if (parsed != null) recentList.add(parsed);
      }
    }
    final rawGenerated = value['generatedAtMs'];
    return HomeWidgetSnapshot(
      continueWatching: continueList,
      recentUpdates: recentList,
      generatedAtMs: rawGenerated is num ? rawGenerated.toInt() : 0,
    );
  }
}

/// 从本地历史与首页数据组装小组件快照：跳过已看完 / 0 进度 / 重复条目。
HomeWidgetSnapshot buildHomeWidgetSnapshot({
  required List<WatchHistoryEntry> history,
  required List<HomeWidgetRecentItem> recentUpdates,
  DateTime? generatedAt,
  int maxContinue = 2,
  int maxRecent = 3,
}) {
  final continueItems = <HomeWidgetContinueItem>[];
  final seenContinue = <String>{};
  for (final entry in history) {
    if (entry.isFinished || entry.position <= Duration.zero) continue;
    if (!seenContinue.add(entry.id)) continue;
    continueItems.add(
      HomeWidgetContinueItem(
        id: entry.id,
        title: entry.film.title,
        progress: entry.progress,
        positionSeconds: entry.position.inSeconds,
      ),
    );
    if (continueItems.length >= maxContinue) break;
  }

  final recentItems = <HomeWidgetRecentItem>[];
  final seenRecent = <String>{};
  for (final item in recentUpdates) {
    if (!seenRecent.add(item.id)) continue;
    recentItems.add(item);
    if (recentItems.length >= maxRecent) break;
  }

  return HomeWidgetSnapshot(
    continueWatching: continueItems,
    recentUpdates: recentItems,
    generatedAtMs: (generatedAt ?? DateTime.now()).millisecondsSinceEpoch,
  );
}

/// 从首页各泳道收集「最近更新」候选：标题含最新 / 新作 / 上架的泳道优先，
/// 其余普通泳道按原顺序补充；不包含「继续观看」泳道。
List<Film> recentFilmsFromFeed(HomeFeed feed) {
  final preferred = <Film>[];
  final others = <Film>[];
  for (final section in feed.sections) {
    if (section.kind == HomeSectionKind.continueWatching) continue;
    final title = section.title.toLowerCase();
    final fresh =
        title.contains('最新') ||
        title.contains('新作') ||
        title.contains('上架') ||
        title.contains('新着') ||
        title.contains('latest') ||
        title.contains('new');
    (fresh ? preferred : others).addAll(section.films);
  }
  return [...preferred, ...others];
}

/// 把首页影片按出现顺序去重，转换成小组件的「最近更新」条目。
List<HomeWidgetRecentItem> recentItemsFromFilms(
  Iterable<Film> films, {
  int limit = 3,
}) {
  final result = <HomeWidgetRecentItem>[];
  final seen = <String>{};
  for (final film in films) {
    if (film.id.isEmpty || film.title.isEmpty) continue;
    if (!seen.add(film.id)) continue;
    result.add(HomeWidgetRecentItem(id: film.id, title: film.title));
    if (result.length >= limit) break;
  }
  return result;
}
