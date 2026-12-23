import 'package:chisa/core/notifications/notification_service.dart';
import 'package:chisa/core/notifications/tag_alerts.dart';
import 'package:chisa/core/settings/tag_subscriptions.dart';
import 'package:chisa/data/providers/storage_providers.dart';
import 'package:chisa/domain/entities/film.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/memory_key_value_store.dart';

void main() {
  Film film(String id, List<String> tags) => Film(
    id: id,
    title: '影片 $id',
    tags: tags,
    durationMinutes: 24,
    artworkSeed: 1,
  );

  test('订阅标签命中新片恰好通知一次，不重复', () async {
    final store = MemoryKeyValueStore();
    final notifications = _MemoryNotificationService();
    final container = ProviderContainer(
      overrides: [
        keyValueStoreProvider.overrideWithValue(store),
        notificationServiceProvider.overrideWithValue(notifications),
      ],
    );
    addTearDown(container.dispose);
    final service = container.read(tagAlertServiceProvider);

    // 订阅前已经看过的片子只进入已见集合，不通知。
    await service.scan([
      film('old', ['科幻']),
    ]);
    expect(notifications.sent, isEmpty);

    await container.read(tagSubscriptionsProvider.notifier).subscribe('科幻');

    // fixture 造一条命中订阅标签的新片。
    final fresh = film('A80', ['科幻', '剧情']);
    expect(
      await service.scan([
        film('old', ['科幻']),
        fresh,
      ]),
      [fresh],
    );
    expect(notifications.sent, hasLength(1));
    expect(notifications.sent.single.$1.id, 'A80');
    expect(notifications.sent.single.$2, '科幻');

    // 同一批结果再拉一次不应重复通知。
    expect(await service.scan([fresh]), isEmpty);
    expect(notifications.sent, hasLength(1));

    // 标签不命中的新片不通知。
    await service.scan([
      film('other', ['运动']),
    ]);
    expect(notifications.sent, hasLength(1));
  });

  test('退订后不再产生通知；已见集合跨启动保留', () async {
    final store = MemoryKeyValueStore();
    final notifications = _MemoryNotificationService();
    final container = ProviderContainer(
      overrides: [
        keyValueStoreProvider.overrideWithValue(store),
        notificationServiceProvider.overrideWithValue(notifications),
      ],
    );
    addTearDown(container.dispose);
    await container.read(tagSubscriptionsProvider.notifier).subscribe('科幻');
    final service = container.read(tagAlertServiceProvider);

    final first = film('new-1', ['科幻']);
    await service.scan([first]);
    expect(notifications.sent, hasLength(1));

    // 重建容器模拟重启，已见集合仍在，不会重复通知。
    final restarted = ProviderContainer(
      overrides: [
        keyValueStoreProvider.overrideWithValue(store),
        notificationServiceProvider.overrideWithValue(notifications),
      ],
    );
    addTearDown(restarted.dispose);
    await restarted.read(tagSubscriptionsProvider.future);
    await restarted.read(tagAlertServiceProvider).scan([first]);
    expect(notifications.sent, hasLength(1));

    await restarted.read(tagSubscriptionsProvider.notifier).unsubscribe('科幻');
    final afterUnsubscribe = film('new-2', ['科幻']);
    expect(
      await restarted.read(tagAlertServiceProvider).scan([afterUnsubscribe]),
      isEmpty,
    );
    expect(notifications.sent, hasLength(1));
  });

  test('同一影片命中多个订阅标签也只通知一次', () async {
    final notifications = _MemoryNotificationService();
    final container = ProviderContainer(
      overrides: [
        keyValueStoreProvider.overrideWithValue(MemoryKeyValueStore()),
        notificationServiceProvider.overrideWithValue(notifications),
      ],
    );
    addTearDown(container.dispose);
    final notifier = container.read(tagSubscriptionsProvider.notifier);
    await notifier.subscribe('科幻');
    await notifier.subscribe('剧情');
    final service = container.read(tagAlertServiceProvider);

    await service.scan([
      film('multi', ['剧情', '科幻']),
    ]);
    expect(notifications.sent, hasLength(1));
  });

  test('首页与搜索并发扫描同一新片也不会重复通知', () async {
    final notifications = _MemoryNotificationService();
    final container = ProviderContainer(
      overrides: [
        keyValueStoreProvider.overrideWithValue(MemoryKeyValueStore()),
        notificationServiceProvider.overrideWithValue(notifications),
      ],
    );
    addTearDown(container.dispose);
    await container.read(tagSubscriptionsProvider.notifier).subscribe('科幻');
    final service = container.read(tagAlertServiceProvider);
    final fresh = film('race', ['科幻']);

    await Future.wait([
      service.scan([fresh]),
      service.scan([fresh]),
    ]);
    expect(notifications.sent, hasLength(1));
  });
}

class _MemoryNotificationService implements NotificationService {
  final List<(Film, String)> sent = [];

  @override
  Future<void> showNewFilm(Film film, {required String matchedTag}) async {
    sent.add((film, matchedTag));
  }
}
