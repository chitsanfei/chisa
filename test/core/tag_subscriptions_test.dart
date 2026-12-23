import 'package:chisa/core/settings/tag_subscriptions.dart';
import 'package:chisa/data/providers/storage_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/memory_key_value_store.dart';

void main() {
  ProviderContainer containerFor(MemoryKeyValueStore store) {
    return ProviderContainer(
      overrides: [keyValueStoreProvider.overrideWithValue(store)],
    );
  }

  test('订阅 / 退订写入 chisa.tagSubscriptions.v1 并在重启后恢复', () async {
    final store = MemoryKeyValueStore();
    final container = containerFor(store);
    addTearDown(container.dispose);

    expect(await container.read(tagSubscriptionsProvider.future), isEmpty);

    final notifier = container.read(tagSubscriptionsProvider.notifier);
    await notifier.subscribe('科幻');
    await notifier.subscribe('剧情');
    await notifier.subscribe('科幻');
    expect(container.read(tagSubscriptionsProvider).value, {'科幻', '剧情'});
    expect(store.values[tagSubscriptionsStorageKey], '["剧情","科幻"]');

    final next = containerFor(store);
    addTearDown(next.dispose);
    expect(await next.read(tagSubscriptionsProvider.future), {'科幻', '剧情'});

    await notifier.unsubscribe('科幻');
    expect(container.read(tagSubscriptionsProvider).value, {'剧情'});
    await notifier.toggle('剧情');
    expect(container.read(tagSubscriptionsProvider).value, isEmpty);
    expect(store.values[tagSubscriptionsStorageKey], '[]');
  });

  test('坏数据与空标签按空订阅处理', () async {
    for (final raw in ['', 'not json', '{"tags":5}', '123']) {
      final container = containerFor(
        MemoryKeyValueStore({tagSubscriptionsStorageKey: raw}),
      );
      addTearDown(container.dispose);
      expect(
        await container.read(tagSubscriptionsProvider.future),
        isEmpty,
        reason: raw,
      );
    }

    expect(decodeTagSubscriptions('{"tags":[" 科幻 ","", 3]}'), {'科幻'});
  });
}
