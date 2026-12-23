import 'dart:convert';

import 'package:chisa/core/watch_stats/watch_time_tracker.dart';
import 'package:chisa/data/providers/storage_providers.dart';
import 'package:chisa/data/providers/watch_stats_providers.dart';
import 'package:chisa/data/repositories/local_watch_stats_repository.dart';
import 'package:chisa/domain/entities/watch_stats.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/memory_key_value_store.dart';

void main() {
  test('自然周从周一开始，只统计本周一至周日的记录', () {
    final now = DateTime(2026, 12, 16, 20);
    expect(watchStatsWeekStart(now), DateTime(2026, 12, 14));

    var data = WatchStatsData.empty;
    // 本周一 1 小时、本周三 30 分钟、本周日 20 分钟，另有上周日与下周一各一条。
    data = data.add(
      category: '奇幻',
      seconds: 3600,
      at: DateTime(2026, 12, 14, 9),
    );
    data = data.add(
      category: '奇幻',
      seconds: 1800,
      at: DateTime(2026, 12, 16, 21),
    );
    data = data.add(
      category: '校園',
      seconds: 1200,
      at: DateTime(2026, 12, 20, 23, 59),
    );
    data = data.add(
      category: '奇幻',
      seconds: 999,
      at: DateTime(2026, 12, 13, 23, 59),
    );
    data = data.add(
      category: '懸疑',
      seconds: 888,
      at: DateTime(2026, 12, 21, 0, 1),
    );

    final snapshot = WatchStatsSnapshot.fromData(data, now: now);
    expect(snapshot.weekStart, DateTime(2026, 12, 14));
    expect(snapshot.weekSeconds, 6600);
    expect(snapshot.isEmpty, isFalse);
    expect(snapshot.days, hasLength(7));
    expect(snapshot.days.first.date, DateTime(2026, 12, 14));
    expect(snapshot.days[0].seconds, 3600);
    expect(snapshot.days[1].seconds, 0);
    expect(snapshot.days[2].seconds, 1800);
    expect(snapshot.days[6].seconds, 1200);
    expect(snapshot.maxDaySeconds, 3600);

    expect(snapshot.categories.map((item) => item.name), ['奇幻', '校園']);
    expect(snapshot.categories.first.seconds, 5400);
    expect(snapshot.categories.first.percentOf(6600), 82);
    expect(snapshot.categories.last.percentOf(6600), 18);
  });

  test('无记录的本周为空快照，无标签类型以空名称统计', () {
    final empty = WatchStatsSnapshot.fromData(
      WatchStatsData.empty,
      now: DateTime(2026, 12, 16),
    );
    expect(empty.isEmpty, isTrue);
    expect(empty.weekSeconds, 0);
    expect(empty.days, hasLength(7));
    expect(empty.days.every((day) => day.seconds == 0), isTrue);
    expect(empty.categories, isEmpty);

    final uncategorized = WatchStatsSnapshot.fromData(
      WatchStatsData.empty.add(
        category: '',
        seconds: 90,
        at: DateTime(2026, 12, 16, 10),
      ),
      now: DateTime(2026, 12, 16),
    );
    expect(uncategorized.weekSeconds, 90);
    expect(uncategorized.categories.single.name, '');
    expect(uncategorized.categories.single.percentOf(90), 100);
  });

  test('超出保留期的日期会被裁剪，JSON 往返与坏数据容错', () {
    var data = WatchStatsData.empty;
    data = data.add(
      category: 'old',
      seconds: 100,
      at: DateTime(2026, 10, 1),
    );
    expect(data.days.containsKey('2026-10-01'), isTrue);
    data = data.add(
      category: 'new',
      seconds: 200,
      at: DateTime(2026, 12, 16),
    );
    expect(data.days.containsKey('2026-10-01'), isFalse);

    final decoded = WatchStatsData.fromJson(
      jsonDecode(jsonEncode(data.toJson())),
    );
    expect(decoded, isNotNull);
    expect(decoded!.days['2026-12-16']!.seconds, 200);
    expect(decoded.days['2026-12-16']!.categories['new'], 200);

    expect(WatchStatsData.fromJson('bad'), isNull);
    expect(WatchStatsData.fromJson({'version': 1, 'days': []}), isNull);
    expect(WatchStatsData.fromJson({'version': 2, 'days': {}}), isNull);

    final messy = WatchStatsData.fromJson({
      'version': 1,
      'days': {
        '2026-12-15': {
          'seconds': 120,
          'categories': {'a': 60, 'b': 'bad', 'c': -5},
        },
        'bad-key': {'seconds': 10},
        '2026-12-14': {'seconds': 30, 'categories': {}},
        '2026-12-13': {'seconds': -1},
      },
    });
    expect(messy, isNotNull);
    expect(messy!.days['2026-12-15']!.seconds, 60);
    expect(messy.days['2026-12-15']!.categories, {'a': 60});
    expect(messy.days['2026-12-14']!.seconds, 30);
    expect(messy.days.containsKey('bad-key'), isFalse);
    expect(messy.days.containsKey('2026-12-13'), isFalse);
  });

  test('播放跟踪忽略拖动跳转，累计整秒并保留不足一秒的余数', () {
    final tracker = WatchTimeTracker();
    Duration s(num seconds) => Duration(milliseconds: (seconds * 1000).round());

    expect(tracker.observe(position: s(0), playing: true), isNull);
    expect(tracker.observe(position: s(3), playing: true), isNull);
    // 前进 60 秒视为拖动跳转，不计入。
    expect(tracker.observe(position: s(63), playing: true), isNull);
    // 跳转后从新位置继续累计：+2 秒 → 共 5 秒落盘。
    expect(tracker.observe(position: s(65), playing: true), 5);

    // 不足整秒的余数保留：+1.6 + 1.7 + 1.8 = 5.1 → 落盘 5 秒。
    expect(tracker.observe(position: s(66.6), playing: true), isNull);
    expect(tracker.observe(position: s(68.3), playing: true), isNull);
    expect(tracker.observe(position: s(70.1), playing: true), 5);

    // 暂停时把剩余整秒刷出；再次采样不重复计数。
    expect(tracker.observe(position: s(70.1), playing: false), isNull);
    expect(tracker.observe(position: s(70.1), playing: false), isNull);

    // 回退跳转不计入；之后正常前进仍从回退位置起算。
    expect(tracker.observe(position: s(10), playing: true), isNull);
    expect(tracker.observe(position: s(8), playing: true), isNull);
    expect(tracker.observe(position: s(10), playing: true), isNull);
    expect(tracker.flush(), 2);

    tracker.reset();
    expect(tracker.flush(), isNull);
  });

  test('统计写入串行持久化并在新容器恢复，坏数据与写失败不影响启动', () async {
    final store = MemoryKeyValueStore();
    DateTime clock() => DateTime(2026, 12, 16, 20);
    final container = ProviderContainer(
      overrides: [
        keyValueStoreProvider.overrideWithValue(store),
        watchStatsClockProvider.overrideWithValue(clock),
      ],
    );
    addTearDown(container.dispose);
    await container.read(watchStatsProvider.future);

    await Future.wait([
      container
          .read(watchStatsProvider.notifier)
          .record(category: '奇幻', seconds: 60),
      container
          .read(watchStatsProvider.notifier)
          .record(category: '奇幻', seconds: 30),
      container
          .read(watchStatsProvider.notifier)
          .record(category: '校園', seconds: 0),
    ]);
    expect(container.read(watchStatsSnapshotProvider).weekSeconds, 90);
    expect(
      container.read(watchStatsSnapshotProvider).categories.single.name,
      '奇幻',
    );
    expect(
      store.values[watchStatsStorageKey],
      contains('"version":1'),
    );

    final second = ProviderContainer(
      overrides: [
        keyValueStoreProvider.overrideWithValue(store),
        watchStatsClockProvider.overrideWithValue(clock),
      ],
    );
    addTearDown(second.dispose);
    await second.read(watchStatsProvider.future);
    final restored = second.read(watchStatsSnapshotProvider);
    expect(restored.weekSeconds, 90);
    expect(restored.categories.single.seconds, 90);

    // 坏 JSON 或写入失败都按空统计 / 内存状态继续。
    final brokenStore = MemoryKeyValueStore({
      watchStatsStorageKey: 'not-json',
    });
    final repository = LocalWatchStatsRepository(store: brokenStore);
    expect((await repository.load()).days, isEmpty);

    brokenStore.writeError = StateError('disk full');
    final failing = ProviderContainer(
      overrides: [
        keyValueStoreProvider.overrideWithValue(brokenStore),
        watchStatsClockProvider.overrideWithValue(clock),
      ],
    );
    addTearDown(failing.dispose);
    await failing.read(watchStatsProvider.future);
    await failing
        .read(watchStatsProvider.notifier)
        .record(category: '奇幻', seconds: 15);
    expect(failing.read(watchStatsSnapshotProvider).weekSeconds, 15);
  });
}
