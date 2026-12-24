import 'package:chisa/app/chisa_app.dart';
import 'package:chisa/core/theme/app_colors.dart';
import 'package:chisa/core/theme/app_theme.dart';
import 'package:chisa/core/theme/dynamic_color.dart';
import 'package:chisa/core/theme/theme_appearance.dart';
import 'package:chisa/core/theme/theme_mode_controller.dart';
import 'package:chisa/data/providers/favorite_providers.dart';
import 'package:chisa/data/providers/home_providers.dart';
import 'package:chisa/data/providers/storage_providers.dart';
import 'package:chisa/data/repositories/local_favorite_repository.dart';
import 'package:chisa/data/repositories/mock_home_repository.dart';
import 'package:chisa/features/age_gate/age_gate_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/memory_key_value_store.dart';

class _FakeDynamicColorSource implements DynamicColorSource {
  _FakeDynamicColorSource(this.palette);

  final DynamicPalette? palette;

  @override
  Future<DynamicPalette?> read() async => palette;
}

const _palette = DynamicPalette(
  primary: Color(0xFF7BD88F),
  primarySoft: Color(0xFFA8F0B4),
  warm: Color(0xFFE8C36A),
  cool: Color(0xFF6FC7E8),
);

void main() {
  test('外观选项会持久化并在重启后恢复', () async {
    final store = MemoryKeyValueStore();
    final first = ProviderContainer(
      overrides: [keyValueStoreProvider.overrideWithValue(store)],
    );
    addTearDown(first.dispose);
    expect(first.read(themeAppearanceProvider).amoledBlack, isFalse);
    expect(first.read(themeAppearanceProvider).dynamicColor, isFalse);

    first.read(themeAppearanceProvider.notifier).setAmoledBlack(true);
    first.read(themeAppearanceProvider.notifier).setDynamicColor(true);
    await Future<void>.delayed(const Duration(milliseconds: 10));
    final saved = store.values['chisa.themeAppearance.v1'];
    expect(saved, contains('"amoledBlack":true'));
    expect(saved, contains('"dynamicColor":true'));

    final second = ProviderContainer(
      overrides: [keyValueStoreProvider.overrideWithValue(store)],
    );
    addTearDown(second.dispose);
    second.read(themeAppearanceProvider);
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(second.read(themeAppearanceProvider).amoledBlack, isTrue);
    expect(second.read(themeAppearanceProvider).dynamicColor, isTrue);
  });

  test('坏数据回退到默认外观', () async {
    final store = MemoryKeyValueStore({
      'chisa.themeAppearance.v1': 'not-json',
    });
    final container = ProviderContainer(
      overrides: [keyValueStoreProvider.overrideWithValue(store)],
    );
    addTearDown(container.dispose);
    container.read(themeAppearanceProvider);
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(container.read(themeAppearanceProvider).amoledBlack, isFalse);
    expect(container.read(themeAppearanceProvider).dynamicColor, isFalse);
  });

  test('AMOLED 纯黑主题使用纯黑背景并保留可读文字', () {
    final theme = AppTheme.dark(amoled: true);
    final colors = theme.extension<AppColors>()!;
    expect(colors.background, const Color(0xFF000000));
    expect(colors.backgroundTop, const Color(0xFF000000));
    expect(colors.surface, const Color(0xFF000000));
    expect(colors.background.computeLuminance(), 0);
    expect(colors.textPrimary.computeLuminance(), greaterThan(0.7));
    expect(theme.brightness, Brightness.dark);
    // 默认深色不受影响。
    expect(AppTheme.dark().extension<AppColors>(), AppColors.dark);
  });

  test('动态取色覆盖强调色，浅色下自动压暗保证对比', () {
    final dark = AppTheme.dark(palette: _palette);
    final darkColors = dark.extension<AppColors>()!;
    expect(darkColors.accent, _palette.primary);
    expect(darkColors.accentSoft, _palette.primarySoft);
    expect(darkColors.warm, _palette.warm);
    expect(darkColors.cool, _palette.cool);
    expect(dark.colorScheme.primary, _palette.primary);

    final light = AppTheme.light(palette: _palette);
    final lightColors = light.extension<AppColors>()!;
    expect(lightColors.accent, isNot(_palette.primary));
    expect(
      lightColors.accent.computeLuminance(),
      lessThan(_palette.primary.computeLuminance()),
    );

    // AMOLED 与动态取色可以叠加。
    final both = AppTheme.dark(amoled: true, palette: _palette);
    final bothColors = both.extension<AppColors>()!;
    expect(bothColors.background, const Color(0xFF000000));
    expect(bothColors.accent, _palette.primary);
  });

  testWidgets('设置页可切换 AMOLED 与动态取色并立即生效', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final store = MemoryKeyValueStore({ageGateStorageKey: 'true'});
    final container = ProviderContainer(
      overrides: [
        keyValueStoreProvider.overrideWithValue(store),
        homeRepositoryProvider.overrideWithValue(const MockHomeRepository()),
        favoriteRepositoryProvider.overrideWithValue(
          LocalFavoriteRepository(store: MemoryKeyValueStore()),
        ),
        dynamicColorSourceProvider.overrideWithValue(
          _FakeDynamicColorSource(_palette),
        ),
      ],
    );
    addTearDown(container.dispose);
    await container.read(appThemeModeProvider.notifier).setMode(ThemeMode.dark);

    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const ChisaApp()),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.person_outline_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('settings-entry')));
    await tester.pumpAndSettle();

    final amoledFinder = find.byKey(const ValueKey('amoled-theme-switch'));
    final dynamicFinder = find.byKey(const ValueKey('dynamic-color-switch'));
    await tester.ensureVisible(amoledFinder);
    await tester.pumpAndSettle();
    expect(tester.widget<Switch>(amoledFinder).value, isFalse);

    await tester.tap(amoledFinder);
    await tester.pumpAndSettle();
    expect(container.read(themeAppearanceProvider).amoledBlack, isTrue);
    final theme = Theme.of(tester.element(amoledFinder));
    expect(theme.extension<AppColors>()!.background, const Color(0xFF000000));

    await tester.ensureVisible(dynamicFinder);
    await tester.pumpAndSettle();
    expect(tester.widget<Switch>(dynamicFinder).value, isFalse);
    await tester.tap(dynamicFinder);
    await tester.pumpAndSettle();
    expect(container.read(themeAppearanceProvider).dynamicColor, isTrue);
    final dynamicTheme = Theme.of(tester.element(dynamicFinder));
    expect(dynamicTheme.extension<AppColors>()!.accent, _palette.primary);
    expect(store.values['chisa.themeAppearance.v1'], contains('"dynamicColor":true'));
  });
}
