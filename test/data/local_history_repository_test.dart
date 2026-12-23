import 'dart:convert';

import 'package:chisa/data/repositories/local_history_repository.dart';
import 'package:chisa/domain/entities/film.dart';
import 'package:chisa/domain/entities/watch_history_entry.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/memory_key_value_store.dart';

void main() {
  late DateTime now;

  LocalHistoryRepository repositoryFor(
    MemoryKeyValueStore store, {
    int limit = maxHistoryEntries,
  }) {
    now = DateTime.utc(2026, 12, 6, 10);
    return LocalHistoryRepository(store: store, clock: () => now, limit: limit);
  }

  Film film(String id) {
    return Film(
      id: id,
      title: '影片 $id',
      tags: const ['裏番'],
      durationMinutes: 24,
      artworkSeed: 4,
      coverUrl: 'https://img.test/$id.jpg',
      durationLabel: '24:00',
      uploader: '社团',
    );
  }

  WatchHistoryEntry entry(
    String id, {
    Duration position = const Duration(minutes: 4),
    Duration duration = const Duration(minutes: 24),
  }) {
    return WatchHistoryEntry(
      film: film(id),
      position: position,
      duration: duration,
      updatedAt: DateTime.utc(2020),
    );
  }

  test('进度与元信息往返，最近观看排在最前', () async {
    final store = MemoryKeyValueStore();
    final repository = repositoryFor(store);

    await repository.upsert(entry('1', position: const Duration(minutes: 3)));
    now = now.add(const Duration(minutes: 5));
    await repository.upsert(entry('2', position: const Duration(minutes: 8)));

    final items = await repository.load();
    expect(items.map((item) => item.id), ['2', '1']);

    final first = items.first;
    expect(first.film.title, '影片 2');
    expect(first.film.coverUrl, 'https://img.test/2.jpg');
    expect(first.position, const Duration(minutes: 8));
    expect(first.duration, const Duration(minutes: 24));
    expect(first.progress, closeTo(1 / 3, 0.0001));
    expect(first.updatedAt, DateTime.utc(2026, 12, 6, 10, 5).toLocal());
  });

  test('同一影片更新进度不产生重复记录', () async {
    final store = MemoryKeyValueStore();
    final repository = repositoryFor(store);

    await repository.upsert(entry('1', position: const Duration(minutes: 2)));
    now = now.add(const Duration(minutes: 2));
    await repository.upsert(entry('1', position: const Duration(minutes: 10)));

    final items = await repository.load();
    expect(items, hasLength(1));
    expect(items.single.position, const Duration(minutes: 10));
  });

  test('超过上限时丢弃最旧记录；clear 清空全部', () async {
    final store = MemoryKeyValueStore();
    final repository = repositoryFor(store, limit: 2);

    await repository.upsert(entry('1'));
    now = now.add(const Duration(minutes: 1));
    await repository.upsert(entry('2'));
    now = now.add(const Duration(minutes: 1));
    await repository.upsert(entry('3'));

    expect((await repository.load()).map((item) => item.id), ['3', '2']);

    await repository.clear();
    expect(await repository.load(), isEmpty);
  });

  test('删除单条；存储损坏时按空历史处理', () async {
    final store = MemoryKeyValueStore();
    final repository = repositoryFor(store);
    await repository.upsert(entry('1'));
    await repository.upsert(entry('2'));

    final afterRemove = await repository.remove('1');
    expect(afterRemove.map((item) => item.id), ['2']);
    expect(await repository.remove('missing'), hasLength(1));

    final broken = MemoryKeyValueStore({historyStorageKey: '{broken'});
    expect(await repositoryFor(broken).load(), isEmpty);

    final partial = MemoryKeyValueStore({
      historyStorageKey: jsonEncode({
        'items': [
          {
            'film': {'id': 'ok', 'title': '可读'},
            'positionMs': 60000,
          },
          {'film': 'bad'},
        ],
      }),
    });
    final items = await repositoryFor(partial).load();
    expect(items, hasLength(1));
    expect(items.single.position, const Duration(minutes: 1));
    expect(items.single.duration, Duration.zero);
  });

  group('schema 迁移', () {
    test('v1 的 ISO 时间会迁移到 v2 的毫秒时间戳', () async {
      final seeded = MemoryKeyValueStore();
      await repositoryFor(seeded).upsert(entry('1'));
      final v2 = jsonDecode(seeded.values[historyStorageKey]!) as Map;
      final v2Item = (v2['items'] as List).single as Map;

      final v1 = {
        'version': 1,
        'items': [
          {
            'film': v2Item['film'],
            'positionMs': v2Item['positionMs'],
            'durationMs': v2Item['durationMs'],
            'updatedAt': now.toUtc().toIso8601String(),
          },
        ],
      };
      final store = MemoryKeyValueStore({
        legacyHistoryStorageKey: jsonEncode(v1),
      });

      final items = await repositoryFor(store).load();
      expect(items, hasLength(1));
      expect(items.single.id, '1');
      expect(items.single.updatedAt, now.toLocal());

      final migrated =
          jsonDecode(store.values[historyStorageKey]!) as Map<String, dynamic>;
      expect(migrated['version'], historySchemaVersion);
      final migratedItem = (migrated['items'] as List).single as Map;
      expect(migratedItem['updatedAtMs'], isA<int>());
      expect(migratedItem['updatedAt'], isNull);
    });

    test('比当前更新的 schema 按空历史处理，不误读', () async {
      final store = MemoryKeyValueStore({
        historyStorageKey: jsonEncode({
          'version': historySchemaVersion + 1,
          'items': [
            {
              'film': {'id': 'future', 'title': '未来版本'},
              'positionMs': 1000,
            },
          ],
        }),
      });

      expect(await repositoryFor(store).load(), isEmpty);
    });
  });
}
