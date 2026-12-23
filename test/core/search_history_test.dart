import 'dart:convert';

import 'package:chisa/data/providers/storage_providers.dart';
import 'package:chisa/features/discover/application/search_history_notifier.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/memory_key_value_store.dart';

void main() {
  test('最近搜索去重、MRU、最多 10 条并跨重启恢复', () async {
    final store = MemoryKeyValueStore();
    final first = ProviderContainer(
      overrides: [keyValueStoreProvider.overrideWithValue(store)],
    );
    addTearDown(first.dispose);

    final notifier = first.read(searchHistoryProvider.notifier);
    await _flush();

    for (var i = 0; i < 12; i++) {
      notifier.record('keyword-$i');
    }
    notifier.record('keyword-5');
    await _flush();

    final history = first.read(searchHistoryProvider);
    expect(history.length, 10);
    expect(history.first, 'keyword-5');
    expect(history.where((item) => item == 'keyword-5').length, 1);
    expect(history, isNot(contains('keyword-0')));
    expect(store.values[SearchHistoryNotifier.storageKey], isNotNull);

    final second = ProviderContainer(
      overrides: [keyValueStoreProvider.overrideWithValue(store)],
    );
    addTearDown(second.dispose);
    second.read(searchHistoryProvider);
    await _flush();

    expect(second.read(searchHistoryProvider), history);
  });

  test('清空后写入空列表，坏数据回退为空', () async {
    final store = MemoryKeyValueStore({
      SearchHistoryNotifier.storageKey: '["A","b","A"]',
    });
    final container = ProviderContainer(
      overrides: [keyValueStoreProvider.overrideWithValue(store)],
    );
    addTearDown(container.dispose);

    container.read(searchHistoryProvider);
    await _flush();
    expect(container.read(searchHistoryProvider), ['A', 'b']);

    container.read(searchHistoryProvider.notifier).clear();
    await _flush();
    expect(container.read(searchHistoryProvider), isEmpty);

    final broken = ProviderContainer(
      overrides: [
        keyValueStoreProvider.overrideWithValue(
          MemoryKeyValueStore({
            SearchHistoryNotifier.storageKey: '{"not":"a list"}',
          }),
        ),
      ],
    );
    addTearDown(broken.dispose);
    broken.read(searchHistoryProvider);
    await _flush();
    expect(broken.read(searchHistoryProvider), isEmpty);
  });

  test('单条删除忽略大小写并持久化，缺失关键词无副作用', () async {
    final store = MemoryKeyValueStore({
      SearchHistoryNotifier.storageKey: jsonEncode(['科幻', 'Campus', '校園']),
    });
    final first = ProviderContainer(
      overrides: [keyValueStoreProvider.overrideWithValue(store)],
    );
    addTearDown(first.dispose);

    first.read(searchHistoryProvider);
    await _flush();
    final notifier = first.read(searchHistoryProvider.notifier);

    notifier.remove('  campus ');
    await _flush();
    expect(first.read(searchHistoryProvider), ['科幻', '校園']);
    expect(
      store.values[SearchHistoryNotifier.storageKey],
      isNot(contains('Campus')),
    );

    notifier.remove('不存在');
    await _flush();
    expect(first.read(searchHistoryProvider), ['科幻', '校園']);

    notifier.remove('科幻');
    await _flush();
    expect(first.read(searchHistoryProvider), ['校園']);

    final second = ProviderContainer(
      overrides: [keyValueStoreProvider.overrideWithValue(store)],
    );
    addTearDown(second.dispose);
    second.read(searchHistoryProvider);
    await _flush();
    expect(second.read(searchHistoryProvider), ['校園']);
  });
}

Future<void> _flush() => Future<void>.delayed(const Duration(milliseconds: 10));
