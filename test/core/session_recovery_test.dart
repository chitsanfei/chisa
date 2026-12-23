import 'package:chisa/core/session/session_recovery.dart';
import 'package:chisa/data/providers/storage_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/memory_key_value_store.dart';

void main() {
  const key = SessionRecoveryNotifier.storageKey;

  ProviderContainer containerFor(MemoryKeyValueStore store) {
    return ProviderContainer(
      overrides: [keyValueStoreProvider.overrideWithValue(store)],
    );
  }

  SessionSnapshot marker({String? route}) => SessionSnapshot(
    startedAt: DateTime.utc(2026, 12, 6, 12),
    lastRoute: route,
  );

  test('读到残留标记时给出上一会话与最后页面', () async {
    final store = MemoryKeyValueStore({
      key: marker(route: '/library').encode(),
    });
    final container = containerFor(store);
    addTearDown(container.dispose);

    final state = await container.read(sessionRecoveryProvider.future);
    expect(state.hasPrevious, isTrue);
    expect(state.previous!.lastRoute, '/library');

    // 启动时立刻写入本会话标记，下次崩溃才有东西可读。
    final written = SessionSnapshot.tryDecode(store.values[key]);
    expect(written, isNotNull);
    expect(written!.lastRoute, isNull);
    expect(written.startedAt, isNot(marker().startedAt));
  });

  test('没有残留标记时不提示', () async {
    final container = containerFor(MemoryKeyValueStore());
    addTearDown(container.dispose);

    final state = await container.read(sessionRecoveryProvider.future);
    expect(state.hasPrevious, isFalse);
    expect(state.previous, isNull);
  });

  test('路由变化落盘，下次启动可继续', () async {
    final store = MemoryKeyValueStore();
    final container = containerFor(store);
    addTearDown(container.dispose);
    await container.read(sessionRecoveryProvider.future);

    final notifier = container.read(sessionRecoveryProvider.notifier);
    await notifier.recordRoute('/watch/7/play?t=95');
    await notifier.recordRoute('/watch/7/play?t=95');

    final written = SessionSnapshot.tryDecode(store.values[key]);
    expect(written!.lastRoute, '/watch/7/play?t=95');

    final next = containerFor(store);
    addTearDown(next.dispose);
    final state = await next.read(sessionRecoveryProvider.future);
    expect(state.previous!.lastRoute, '/watch/7/play?t=95');
  });

  test('正常退出清除标记，回到前台重新开始', () async {
    final store = MemoryKeyValueStore();
    final container = containerFor(store);
    addTearDown(container.dispose);
    await container.read(sessionRecoveryProvider.future);

    final notifier = container.read(sessionRecoveryProvider.notifier);
    await notifier.recordRoute('/profile');
    expect(store.values.containsKey(key), isTrue);

    await notifier.markCleanExit();
    expect(store.values.containsKey(key), isFalse);

    final next = containerFor(store);
    addTearDown(next.dispose);
    expect(
      (await next.read(sessionRecoveryProvider.future)).hasPrevious,
      isFalse,
    );

    await notifier.markStarted();
    expect(store.values.containsKey(key), isTrue);
    expect(SessionSnapshot.tryDecode(store.values[key])!.lastRoute, isNull);
  });

  test('收起提示不会删除当前会话标记', () async {
    final store = MemoryKeyValueStore({
      key: marker(route: '/library').encode(),
    });
    final container = containerFor(store);
    addTearDown(container.dispose);
    await container.read(sessionRecoveryProvider.future);

    final notifier = container.read(sessionRecoveryProvider.notifier);
    await notifier.dismissRecovery();
    expect(container.read(sessionRecoveryProvider).value!.hasPrevious, isFalse);
    expect(store.values.containsKey(key), isTrue);
  });

  test('坏数据一律不恢复，非本地路由被丢弃', () async {
    for (final raw in ['not json', '[]', '{"startedAt":"yesterday"}']) {
      final container = containerFor(MemoryKeyValueStore({key: raw}));
      addTearDown(container.dispose);
      final state = await container.read(sessionRecoveryProvider.future);
      expect(state.hasPrevious, isFalse, reason: raw);
    }

    final container = containerFor(
      MemoryKeyValueStore({
        key: '{"startedAt":1,"lastRoute":"https://evil.test"}',
      }),
    );
    addTearDown(container.dispose);
    final state = await container.read(sessionRecoveryProvider.future);
    expect(state.hasPrevious, isTrue);
    expect(state.previous!.lastRoute, isNull);
  });
}
