import 'package:chisa/data/providers/favorite_providers.dart';
import 'package:chisa/data/repositories/local_favorite_repository.dart';
import 'package:chisa/domain/entities/film.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/memory_key_value_store.dart';

void main() {
  Film film(String id) {
    return Film(
      id: id,
      title: '影片 $id',
      tags: const ['3DCG'],
      durationMinutes: 20,
      artworkSeed: 3,
      coverUrl: 'https://img.test/$id.jpg',
      durationLabel: '20:00',
      uploader: '社团',
    );
  }

  ProviderContainer containerFor(MemoryKeyValueStore store) {
    return ProviderContainer(
      overrides: [
        favoriteRepositoryProvider.overrideWithValue(
          LocalFavoriteRepository(
            store: store,
            clock: () => DateTime.utc(2026, 12, 6, 12),
          ),
        ),
      ],
    );
  }

  test('收藏 / 取消收藏会更新状态并持久化', () async {
    final store = MemoryKeyValueStore();
    final container = containerFor(store);
    addTearDown(container.dispose);

    expect(await container.read(favoritesProvider.future), isEmpty);

    final added = await container
        .read(favoritesProvider.notifier)
        .toggle(film('1'));
    expect(added, isTrue);
    expect(container.read(isFavoriteProvider('1')), isTrue);
    expect(container.read(isFavoriteProvider('2')), isFalse);
    expect(container.read(favoritesProvider).value?.single.film.id, '1');

    final removed = await container
        .read(favoritesProvider.notifier)
        .toggle(film('1'));
    expect(removed, isFalse);
    expect(container.read(isFavoriteProvider('1')), isFalse);
    expect(container.read(favoritesProvider).value, isEmpty);
    expect(store.values, isNotEmpty);
  });

  test('收藏跨 ProviderContainer 保留（重新启动后仍可离线读取）', () async {
    final store = MemoryKeyValueStore();
    final first = containerFor(store);
    await first.read(favoritesProvider.notifier).toggle(film('7'));
    first.dispose();

    final second = containerFor(store);
    addTearDown(second.dispose);
    final items = await second.read(favoritesProvider.future);
    expect(items.single.film.title, '影片 7');
    expect(items.single.film.coverUrl, 'https://img.test/7.jpg');
  });

  test('写入失败时状态不变并抛出，界面可提示', () async {
    final store = MemoryKeyValueStore()..writeError = Exception('disk full');
    final container = containerFor(store);
    addTearDown(container.dispose);

    await expectLater(
      container.read(favoritesProvider.notifier).toggle(film('1')),
      throwsException,
    );
    expect(container.read(favoritesProvider).value, isEmpty);
    expect(container.read(isFavoriteProvider('1')), isFalse);
  });
}
