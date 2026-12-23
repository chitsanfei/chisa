import 'package:chisa/core/home_widget/home_widget_snapshot.dart';
import 'package:chisa/domain/entities/film.dart';
import 'package:chisa/domain/entities/home_feed.dart';
import 'package:chisa/domain/entities/watch_history_entry.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Film film(String id, {String title = '影片'}) => Film(
    id: id,
    title: '$title $id',
    tags: const [],
    durationMinutes: 10,
    artworkSeed: 1,
  );

  WatchHistoryEntry entry(
    String id, {
    Duration position = const Duration(minutes: 5),
    Duration duration = const Duration(minutes: 10),
  }) {
    return WatchHistoryEntry(
      film: film(id),
      position: position,
      duration: duration,
      updatedAt: DateTime(2026, 12, 16),
    );
  }

  test('快照跳过已看完 / 零进度 / 重复条目，并限制继续观看与最近更新数量', () {
    final snapshot = buildHomeWidgetSnapshot(
      history: [
        entry('done', position: const Duration(minutes: 10)), // 已看完
        entry('zero', position: Duration.zero), // 零进度
        entry('a', position: const Duration(minutes: 3)),
        entry('a', position: const Duration(minutes: 7)), // 重复
        entry('b', position: const Duration(minutes: 6)),
        entry('c'),
      ],
      recentUpdates: const [
        HomeWidgetRecentItem(id: 'r1', title: '新片 1'),
        HomeWidgetRecentItem(id: 'r1', title: '重复'),
        HomeWidgetRecentItem(id: 'r2', title: '新片 2'),
        HomeWidgetRecentItem(id: 'r3', title: '新片 3'),
        HomeWidgetRecentItem(id: 'r4', title: '新片 4'),
      ],
      generatedAt: DateTime(2026, 12, 16, 12),
    );

    expect(snapshot.continueWatching.map((item) => item.id), ['a', 'b']);
    expect(snapshot.continueWatching.first.progress, closeTo(0.3, 1e-9));
    expect(snapshot.continueWatching.first.positionSeconds, 180);
    expect(snapshot.recentUpdates.map((item) => item.id), [
      'r1',
      'r2',
      'r3',
    ]);
    expect(snapshot.generatedAtMs, DateTime(2026, 12, 16, 12).millisecondsSinceEpoch);
  });

  test('快照 JSON 往返与坏数据容错', () {
    final snapshot = buildHomeWidgetSnapshot(
      history: [entry('a', position: const Duration(minutes: 2))],
      recentUpdates: const [HomeWidgetRecentItem(id: 'r1', title: '新片')],
      generatedAt: DateTime(2026, 12, 16),
    );
    final encoded = snapshot.toJson();
    final decoded = HomeWidgetSnapshot.fromJson(encoded)!;
    expect(decoded.continueWatching.single.id, 'a');
    expect(decoded.continueWatching.single.positionSeconds, 120);
    expect(decoded.recentUpdates.single.title, '新片');
    expect(decoded.generatedAtMs, snapshot.generatedAtMs);

    expect(HomeWidgetSnapshot.fromJsonString('not json'), isNull);
    expect(HomeWidgetSnapshot.fromJsonString(null), isNull);
    final tolerant = HomeWidgetSnapshot.fromJson({
      'continueWatching': [
        {'id': '', 'title': 'bad'},
        {'id': 'ok', 'title': 'ok', 'progress': 2.5, 'positionSeconds': -4},
      ],
      'recentUpdates': 'bad',
    })!;
    expect(tolerant.continueWatching.single.progress, 1.0);
    expect(tolerant.continueWatching.single.positionSeconds, 0);
    expect(tolerant.recentUpdates, isEmpty);
  });

  test('最近更新优先取「最新 / 新作 / 上架」泳道并排除继续观看', () {
    final feed = HomeFeed(
      featured: film('featured'),
      sections: [
        HomeSection(
          title: '继续观看',
          kind: HomeSectionKind.continueWatching,
          films: [film('history')],
        ),
        HomeSection(
          title: '本周热门',
          kind: HomeSectionKind.poster,
          films: [film('hot')],
        ),
        HomeSection(
          title: '新作上架',
          kind: HomeSectionKind.poster,
          films: [film('new1'), film('new2'), film('hot')],
        ),
      ],
    );

    final recent = recentItemsFromFilms(recentFilmsFromFeed(feed));
    expect(recent.map((item) => item.id), ['new1', 'new2', 'hot']);
  });
}
