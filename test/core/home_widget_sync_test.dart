import 'dart:convert';

import 'package:chisa/app/chisa_app.dart';
import 'package:chisa/app/home_widget_sync_host.dart';
import 'package:chisa/core/home_widget/home_widget_snapshot.dart';
import 'package:chisa/core/home_widget/home_widget_sync.dart';
import 'package:chisa/data/providers/favorite_providers.dart';
import 'package:chisa/data/providers/history_providers.dart';
import 'package:chisa/data/providers/home_providers.dart';
import 'package:chisa/data/providers/storage_providers.dart';
import 'package:chisa/data/repositories/local_favorite_repository.dart';
import 'package:chisa/data/repositories/mock_home_repository.dart';
import 'package:chisa/domain/entities/film.dart';
import 'package:chisa/domain/entities/watch_history_entry.dart';
import 'package:chisa/domain/repositories/history_repository.dart';
import 'package:chisa/features/age_gate/age_gate_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/memory_key_value_store.dart';

void main() {
  test('历史与首页分别同步，互不覆盖，重复内容不重复推送', () async {
    final store = MemoryKeyValueStore();
    final bridge = _RecordingBridge();
    final service = HomeWidgetService(store: store, bridge: bridge);

    final history = [
      WatchHistoryEntry(
        film: _film('a', '影片 A'),
        position: const Duration(minutes: 4),
        duration: const Duration(minutes: 10),
        updatedAt: DateTime(2026, 12, 16),
      ),
    ];
    await service.sync(history: history);
    expect(bridge.snapshots, hasLength(1));
    expect(bridge.snapshots.last.continueWatching.single.id, 'a');
    expect(bridge.snapshots.last.recentUpdates, isEmpty);

    await service.sync(
      recentFilms: [_film('r1', '新片 1'), _film('r2', '新片 2')],
    );
    expect(bridge.snapshots, hasLength(2));
    expect(bridge.snapshots.last.continueWatching.single.id, 'a');
    expect(bridge.snapshots.last.recentUpdates.map((item) => item.id), [
      'r1',
      'r2',
    ]);

    // 相同内容再次同步不应重复推送。
    await service.sync(history: history);
    await service.sync(
      recentFilms: [_film('r1', '新片 1'), _film('r2', '新片 2')],
    );
    expect(bridge.snapshots, hasLength(2));

    // 新实例（模拟重启）从本机缓存恢复最近更新，再同步新历史时保留。
    final restarted = HomeWidgetService(store: store, bridge: bridge);
    await restarted.sync(
      history: [
        WatchHistoryEntry(
          film: _film('b', '影片 B'),
          position: const Duration(minutes: 2),
          duration: const Duration(minutes: 10),
          updatedAt: DateTime(2026, 12, 16),
        ),
      ],
    );
    expect(bridge.snapshots, hasLength(3));
    expect(bridge.snapshots.last.continueWatching.single.id, 'b');
    expect(bridge.snapshots.last.recentUpdates.map((item) => item.id), [
      'r1',
      'r2',
    ]);

    final cached =
        jsonDecode(store.values[HomeWidgetService.storageKey]!) as Map;
    expect((cached['continueWatching'] as List).single['id'], 'b');
  });

  test('原生桥失败不影响本地快照写入', () async {
    final store = MemoryKeyValueStore();
    final service = HomeWidgetService(store: store, bridge: _ThrowingBridge());
    await service.sync(recentFilms: [_film('r1', '新片 1')]);
    expect(store.values[HomeWidgetService.storageKey], isNotNull);
  });

  testWidgets('HomeWidgetSyncHost 在历史加载后推送继续观看', (tester) async {
    final bridge = _RecordingBridge();
    final container = ProviderContainer(
      overrides: [
        keyValueStoreProvider.overrideWithValue(MemoryKeyValueStore()),
        homeWidgetBridgeProvider.overrideWithValue(bridge),
        historyRepositoryProvider.overrideWithValue(
          _FakeHistoryRepository([
            WatchHistoryEntry(
              film: _film('a', '影片 A'),
              position: const Duration(minutes: 3),
              duration: const Duration(minutes: 10),
              updatedAt: DateTime(2026, 12, 16),
            ),
          ]),
        ),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: HomeWidgetSyncHost(child: Text('child')),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('child'), findsOneWidget);
    expect(bridge.snapshots, isNotEmpty);
    expect(bridge.snapshots.last.continueWatching.single.id, 'a');
  });

  testWidgets('首页拿到 feed 后把最近更新写入小组件', (tester) async {
    final bridge = _RecordingBridge();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          keyValueStoreProvider.overrideWithValue(
            MemoryKeyValueStore({ageGateStorageKey: 'true'}),
          ),
          homeRepositoryProvider.overrideWithValue(const MockHomeRepository()),
          favoriteRepositoryProvider.overrideWithValue(
            LocalFavoriteRepository(store: MemoryKeyValueStore()),
          ),
          homeWidgetBridgeProvider.overrideWithValue(bridge),
        ],
        child: const ChisaApp(),
      ),
    );
    await tester.pumpAndSettle();

    final latest = bridge.snapshots.last;
    expect(latest.recentUpdates.map((item) => item.id), [
      'moon-monologue',
      'day-dream',
      'tide-between',
    ]);
  });
}

Film _film(String id, String title) => Film(
  id: id,
  title: title,
  tags: const [],
  durationMinutes: 10,
  artworkSeed: 1,
);

class _RecordingBridge implements HomeWidgetBridge {
  final List<HomeWidgetSnapshot> snapshots = [];

  @override
  Future<void> update(HomeWidgetSnapshot snapshot) async {
    snapshots.add(snapshot);
  }
}

class _ThrowingBridge implements HomeWidgetBridge {
  @override
  Future<void> update(HomeWidgetSnapshot snapshot) async {
    throw StateError('no platform');
  }
}

class _FakeHistoryRepository implements HistoryRepository {
  _FakeHistoryRepository(this.items);

  final List<WatchHistoryEntry> items;

  @override
  Future<void> clear() async {}

  @override
  Future<List<WatchHistoryEntry>> load() async => items;

  @override
  Future<List<WatchHistoryEntry>> remove(String filmId) async => items;

  @override
  Future<List<WatchHistoryEntry>> upsert(WatchHistoryEntry entry) async =>
      items;
}
