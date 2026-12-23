import 'dart:convert';

import 'package:chisa/data/repositories/local_favorite_repository.dart';
import 'package:chisa/domain/entities/film.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/memory_key_value_store.dart';

void main() {
  late DateTime now;

  LocalFavoriteRepository repositoryFor(MemoryKeyValueStore store) {
    now = DateTime.utc(2026, 12, 6, 10);
    return LocalFavoriteRepository(store: store, clock: () => now);
  }

  Film film(String id, {String? title, String? coverUrl, double? progress}) {
    return Film(
      id: id,
      title: title ?? '影片 $id',
      tagline: '副标题 $id',
      tags: const ['裏番', '3DCG'],
      durationMinutes: 25,
      artworkSeed: 7,
      progress: progress,
      progressLabel: 'EP.03',
      coverUrl: coverUrl,
      durationLabel: '25:15',
      ratingPercent: 92,
      viewsLabel: '4.3萬次',
      uploader: '社团 $id',
      uploadedAtLabel: '6小時前',
    );
  }

  test('收藏元信息完整往返，最近收藏排在最前', () async {
    final store = MemoryKeyValueStore();
    final repository = repositoryFor(store);

    await repository.upsert(film('1', progress: 0.4));
    now = now.add(const Duration(minutes: 5));
    await repository.upsert(film('2', coverUrl: 'https://img.test/2.jpg'));

    final items = await repository.load();
    expect(items.map((item) => item.id), ['2', '1']);

    final first = items.first.film;
    expect(first.title, '影片 2');
    expect(first.tagline, '副标题 2');
    expect(first.tags, ['裏番', '3DCG']);
    expect(first.durationMinutes, 25);
    expect(first.durationLabel, '25:15');
    expect(first.artworkSeed, 7);
    expect(first.ratingPercent, 92);
    expect(first.viewsLabel, '4.3萬次');
    expect(first.uploader, '社团 2');
    expect(first.uploadedAtLabel, '6小時前');
    expect(first.coverUrl, 'https://img.test/2.jpg');
    expect(items.last.film.progress, 0.4);
    expect(items.last.savedAt, DateTime.utc(2026, 12, 6, 10).toLocal());
  });

  test('重复收藏按 id 去重并移到最前，取消不存在的 id 视为成功', () async {
    final store = MemoryKeyValueStore();
    final repository = repositoryFor(store);

    await repository.upsert(film('1', title: '旧标题'));
    now = now.add(const Duration(minutes: 5));
    await repository.upsert(film('2'));
    now = now.add(const Duration(minutes: 5));
    await repository.upsert(film('1', title: '新标题'));

    final items = await repository.load();
    expect(items.map((item) => item.id), ['1', '2']);
    expect(items.first.film.title, '新标题');

    final unchanged = await repository.remove('missing');
    expect(unchanged.map((item) => item.id), ['1', '2']);

    final afterRemove = await repository.remove('1');
    expect(afterRemove.map((item) => item.id), ['2']);
    expect((await repository.load()).map((item) => item.id), ['2']);
  });

  test('并发写入被串行化，不会互相覆盖', () async {
    final store = MemoryKeyValueStore();
    final repository = repositoryFor(store);

    await Future.wait([
      repository.upsert(film('1')),
      repository.upsert(film('2')),
      repository.upsert(film('3')),
    ]);

    final items = await repository.load();
    expect(items.map((item) => item.id).toSet(), {'1', '2', '3'});
  });

  test('存储内容损坏时按空收藏处理，坏条目单独跳过', () async {
    final invalidJson = MemoryKeyValueStore({favoriteStorageKey: '{not json'});
    expect(await repositoryFor(invalidJson).load(), isEmpty);

    final wrongShape = MemoryKeyValueStore({
      favoriteStorageKey: jsonEncode([1, 2, 3]),
    });
    expect(await repositoryFor(wrongShape).load(), isEmpty);

    final partiallyBroken = MemoryKeyValueStore({
      favoriteStorageKey: jsonEncode({
        'version': 1,
        'items': [
          {
            'savedAt': '2026-12-06T10:00:00Z',
            'film': {'id': 'ok'},
          },
          {'savedAt': 'oops', 'film': 'not a map'},
          {
            'savedAt': '2026-12-06T10:00:00Z',
            'film': {'title': '缺 id'},
          },
        ],
      }),
    });
    final items = await repositoryFor(partiallyBroken).load();
    expect(items, isEmpty, reason: '缺少 title 的条目也应视为坏条目');

    final oneValid = MemoryKeyValueStore({
      favoriteStorageKey: jsonEncode({
        'version': 1,
        'items': [
          {
            'savedAt': '2026-12-06T10:00:00Z',
            'film': {
              'id': 'ok',
              'title': '可以读',
              'tags': ['a', 3],
              'durationMinutes': 12,
              'artworkSeed': 2,
            },
          },
        ],
      }),
    });
    final valid = await repositoryFor(oneValid).load();
    expect(valid, hasLength(1));
    expect(valid.single.film.title, '可以读');
    expect(valid.single.film.tags, ['a']);
  });

  test('写入失败向上抛出，交给界面提示', () async {
    final store = MemoryKeyValueStore()..writeError = Exception('disk full');
    final repository = repositoryFor(store);

    await expectLater(repository.upsert(film('1')), throwsException);
  });
}
