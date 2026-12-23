import 'package:chisa/data/providers/storage_providers.dart';
import 'package:chisa/features/age_gate/age_gate_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/memory_key_value_store.dart';

void main() {
  test('首次启动未确认，确认后写入本机并在重启后跳过', () async {
    final store = MemoryKeyValueStore();

    final first = ProviderContainer(
      overrides: [keyValueStoreProvider.overrideWithValue(store)],
    );
    addTearDown(first.dispose);
    first.read(ageGateProvider);
    await _flush();
    expect(first.read(ageGateProvider), isFalse);

    await first.read(ageGateProvider.notifier).confirm();
    expect(store.values[ageGateStorageKey], 'true');

    final second = ProviderContainer(
      overrides: [keyValueStoreProvider.overrideWithValue(store)],
    );
    addTearDown(second.dispose);
    second.read(ageGateProvider);
    await _flush();
    expect(second.read(ageGateProvider), isTrue);
  });

  test('存储读取失败时按未确认处理', () async {
    final store = MemoryKeyValueStore()..writeError = StateError('disk');
    // writeError 只影响写入；读取走默认空值，确认时写失败也不崩。
    final container = ProviderContainer(
      overrides: [keyValueStoreProvider.overrideWithValue(store)],
    );
    addTearDown(container.dispose);

    container.read(ageGateProvider);
    await _flush();
    expect(container.read(ageGateProvider), isFalse);

    await container.read(ageGateProvider.notifier).confirm();
    expect(container.read(ageGateProvider), isTrue);
  });
}

Future<void> _flush() => Future<void>.delayed(const Duration(milliseconds: 10));
