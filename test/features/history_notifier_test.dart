import 'package:chisa/data/providers/history_providers.dart';
import 'package:chisa/data/repositories/local_history_repository.dart';
import 'package:chisa/domain/entities/film.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/memory_key_value_store.dart';

void main() {
  const film = Film(
    id: '1',
    title: '影片 1',
    tags: ['裏番'],
    durationMinutes: 24,
    artworkSeed: 1,
    coverUrl: 'https://img.test/1.jpg',
  );

  ProviderContainer containerFor(MemoryKeyValueStore store) {
    return ProviderContainer(
      overrides: [
        historyRepositoryProvider.overrideWithValue(
          LocalHistoryRepository(
            store: store,
            clock: () => DateTime.utc(2026, 12, 6, 12),
          ),
        ),
      ],
    );
  }

  test('记录进度、跨容器保留、删除与清空', () async {
    final store = MemoryKeyValueStore();
    final container = containerFor(store);
    addTearDown(container.dispose);

    await container
        .read(historyProvider.notifier)
        .record(
          film: film,
          position: const Duration(minutes: 6),
          duration: const Duration(minutes: 24),
        );

    var items = container.read(historyProvider).value;
    expect(items, hasLength(1));
    expect(items!.single.position, const Duration(minutes: 6));
    expect(container.read(historyProvider.notifier).state.value, items);

    final second = containerFor(store);
    addTearDown(second.dispose);
    items = await second.read(historyProvider.future);
    expect(items.single.film.title, '影片 1');
    expect(items.single.progress, closeTo(0.25, 0.0001));

    await second.read(historyProvider.notifier).remove('1');
    expect(second.read(historyProvider).value, isEmpty);

    await second
        .read(historyProvider.notifier)
        .record(
          film: film,
          position: const Duration(minutes: 2),
          duration: const Duration(minutes: 24),
        );
    expect(second.read(historyProvider).value, hasLength(1));

    await second.read(historyProvider.notifier).clear();
    expect(second.read(historyProvider).value, isEmpty);
  });

  test('过短的打开不写入历史；续播位置在看完后为空', () async {
    final container = containerFor(MemoryKeyValueStore());
    addTearDown(container.dispose);

    await container
        .read(historyProvider.notifier)
        .record(
          film: film,
          position: const Duration(seconds: 1),
          duration: const Duration(minutes: 24),
        );
    expect(await container.read(historyProvider.future), isEmpty);

    await container
        .read(historyProvider.notifier)
        .record(
          film: film,
          position: const Duration(minutes: 12),
          duration: const Duration(minutes: 24),
        );
    expect(
      container.read(resumePositionProvider('1')),
      const Duration(minutes: 12),
    );

    await container
        .read(historyProvider.notifier)
        .record(
          film: film,
          position: const Duration(minutes: 23, seconds: 30),
          duration: const Duration(minutes: 24),
        );
    expect(container.read(resumePositionProvider('1')), isNull);
  });
}
