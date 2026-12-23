import 'package:chisa/core/theme/app_colors.dart';
import 'package:chisa/core/theme/app_theme.dart';
import 'package:chisa/core/theme/theme_mode_controller.dart';
import 'package:chisa/data/providers/storage_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/memory_key_value_store.dart';

void main() {
  test('主题模式选择会持久化并在重启后恢复', () async {
    final store = MemoryKeyValueStore();

    final first = ProviderContainer(
      overrides: [keyValueStoreProvider.overrideWithValue(store)],
    );
    addTearDown(first.dispose);
    expect(first.read(appThemeModeProvider), ThemeMode.system);

    await first.read(appThemeModeProvider.notifier).setMode(ThemeMode.light);

    final second = ProviderContainer(
      overrides: [keyValueStoreProvider.overrideWithValue(store)],
    );
    addTearDown(second.dispose);
    // 第一次读取触发 build，恢复是异步的，等它完成。
    second.read(appThemeModeProvider);
    await _flush();
    expect(second.read(appThemeModeProvider), ThemeMode.light);
  });

  test('深浅主题都挂载同一套 AppColors token', () {
    final dark = AppTheme.dark();
    final light = AppTheme.light();

    expect(dark.extension<AppColors>(), AppColors.dark);
    expect(light.extension<AppColors>(), AppColors.light);
    expect(dark.brightness, Brightness.dark);
    expect(light.brightness, Brightness.light);

    // 浅色底必须比深色底亮，文字则相反，避免两套 token 写反。
    expect(
      AppColors.light.background.computeLuminance(),
      greaterThan(AppColors.dark.background.computeLuminance()),
    );
    expect(
      AppColors.light.textPrimary.computeLuminance(),
      lessThan(AppColors.dark.textPrimary.computeLuminance()),
    );
  });
}

Future<void> _flush() async {
  await Future<void>.delayed(const Duration(milliseconds: 10));
}
