import 'package:chisa/data/providers/home_providers.dart';
import 'package:chisa/domain/entities/film.dart';
import 'package:chisa/domain/entities/home_feed.dart';
import 'package:chisa/domain/entities/watch_history_entry.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const featured = Film(
    id: 'featured',
    title: '头图',
    tags: [],
    durationMinutes: 30,
    artworkSeed: 1,
  );

  Film film(String id) => Film(
    id: id,
    title: '影片 $id',
    tags: const [],
    durationMinutes: 30,
    artworkSeed: 2,
  );

  WatchHistoryEntry entry(
    String id, {
    Duration position = const Duration(minutes: 5),
    Duration duration = const Duration(minutes: 30),
  }) {
    return WatchHistoryEntry(
      film: film(id),
      position: position,
      duration: duration,
      updatedAt: DateTime.utc(2026, 12, 15),
    );
  }

  HomeFeed feedWithMockLane() => HomeFeed(
    featured: featured,
    sections: [
      HomeSection(
        title: '继续观看',
        kind: HomeSectionKind.continueWatching,
        films: [film('mock')],
      ),
      const HomeSection(title: '热门', kind: HomeSectionKind.poster, films: []),
    ],
  );

  test('未看完的历史插到最前，最多 6 条并保持最近顺序', () {
    final history = [
      for (var i = 0; i < 8; i++)
        entry('$i', position: Duration(minutes: 5 + i)),
    ];

    final merged = mergeContinueWatching(feedWithMockLane(), history);

    expect(merged.sections.first.kind, HomeSectionKind.continueWatching);
    expect(merged.sections.first.films.map((film) => film.id), [
      '0',
      '1',
      '2',
      '3',
      '4',
      '5',
    ]);
    // 历史进度覆盖快照里的空进度。
    expect(merged.sections.first.films.first.progress, closeTo(5 / 30, 1e-9));
    // 站点 / mock 自带的继续观看泳道被替换，普通泳道保留。
    expect(
      merged.sections.where(
        (section) => section.kind == HomeSectionKind.continueWatching,
      ),
      hasLength(1),
    );
    expect(merged.sections.last.title, '热门');
  });

  test('已看完、0 进度与重复记录不展示', () {
    final merged = mergeContinueWatching(feedWithMockLane(), [
      entry('finished', position: const Duration(minutes: 29)),
      entry('zero', position: Duration.zero),
      entry('ok'),
      entry('ok'),
    ]);

    final lane = merged.sections.first;
    expect(lane.films.map((film) => film.id), ['ok']);
    expect(lane.films.single.progress, closeTo(5 / 30, 1e-9));
  });

  test('没有可续播历史时不添加空泳道', () {
    for (final history in [
      <WatchHistoryEntry>[],
      [entry('finished', position: const Duration(minutes: 30))],
    ]) {
      final merged = mergeContinueWatching(feedWithMockLane(), history);
      expect(
        merged.sections.where(
          (section) => section.kind == HomeSectionKind.continueWatching,
        ),
        isEmpty,
      );
      expect(merged.sections.single.title, '热门');
    }
  });

  test('时长未知的历史不当作已看完', () {
    final merged = mergeContinueWatching(feedWithMockLane(), [
      entry(
        'unknown',
        position: const Duration(minutes: 5),
        duration: Duration.zero,
      ),
    ]);

    expect(merged.sections.first.films.single.id, 'unknown');
    expect(merged.sections.first.films.single.progress, 0);
  });
}
