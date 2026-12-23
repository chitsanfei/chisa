import 'package:chisa/core/i18n/app_strings.dart';
import 'package:chisa/core/i18n/language_settings.dart';
import 'package:chisa/data/providers/storage_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/memory_key_value_store.dart';

void main() {
  test('默认语言为繁体中文，切换后持久化并在重启后恢复', () async {
    final store = MemoryKeyValueStore();

    final first = ProviderContainer(
      overrides: [keyValueStoreProvider.overrideWithValue(store)],
    );
    addTearDown(first.dispose);
    expect(first.read(appLanguageProvider), AppLanguage.zhHant);

    await first.read(appLanguageProvider.notifier).setLanguage(AppLanguage.ja);
    expect(store.values[appLanguageStorageKey], 'ja');

    final second = ProviderContainer(
      overrides: [keyValueStoreProvider.overrideWithValue(store)],
    );
    addTearDown(second.dispose);
    second.read(appLanguageProvider);
    await _flush();
    expect(second.read(appLanguageProvider), AppLanguage.ja);
  });

  test('无法识别的已存语言回退到默认值', () async {
    final store = MemoryKeyValueStore({appLanguageStorageKey: 'fr'});
    final container = ProviderContainer(
      overrides: [keyValueStoreProvider.overrideWithValue(store)],
    );
    addTearDown(container.dispose);
    container.read(appLanguageProvider);
    await _flush();
    expect(container.read(appLanguageProvider), AppLanguage.zhHant);
  });

  test('写盘失败不影响当前会话的语言切换', () async {
    final store = MemoryKeyValueStore()..writeError = StateError('disk full');
    final container = ProviderContainer(
      overrides: [keyValueStoreProvider.overrideWithValue(store)],
    );
    addTearDown(container.dispose);
    await container
        .read(appLanguageProvider.notifier)
        .setLanguage(AppLanguage.en);
    expect(container.read(appLanguageProvider), AppLanguage.en);
  });
}

Future<void> _flush() async {
  await Future<void>.delayed(const Duration(milliseconds: 10));
}
