import 'package:chisa/core/i18n/app_strings.dart';
import 'package:chisa/core/settings/playback_settings.dart';
import 'package:chisa/core/theme/app_theme.dart';
import 'package:chisa/data/providers/storage_providers.dart';
import 'package:chisa/features/profile/presentation/profile_settings_page.dart';
import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../support/memory_key_value_store.dart';

void main() {
  test('画质与倍速会持久化并在重启后恢复', () async {
    final store = MemoryKeyValueStore();
    final first = ProviderContainer(
      overrides: [keyValueStoreProvider.overrideWithValue(store)],
    );
    addTearDown(first.dispose);

    expect(first.read(playbackSettingsProvider).speed, 1.0);
    expect(first.read(playbackSettingsProvider).preferredQuality, isNull);
    expect(first.read(playbackSettingsProvider).introSkipSeconds, 0);
    expect(first.read(playbackSettingsProvider).outroSkipSeconds, 0);

    first.read(playbackSettingsProvider.notifier).setPreferredQuality(1080);
    first.read(playbackSettingsProvider.notifier).setSpeed(1.5);
    first.read(playbackSettingsProvider.notifier).setIntroSkipSeconds(10);
    first.read(playbackSettingsProvider.notifier).setOutroSkipSeconds(20);
    await _flush();

    expect(store.values['chisa.playbackSettings.v1'], isNotNull);

    final second = ProviderContainer(
      overrides: [keyValueStoreProvider.overrideWithValue(store)],
    );
    addTearDown(second.dispose);
    second.read(playbackSettingsProvider);
    await _flush();

    final restored = second.read(playbackSettingsProvider);
    expect(restored.preferredQuality, 1080);
    expect(restored.speed, 1.5);
    expect(restored.introSkipSeconds, 10);
    expect(restored.outroSkipSeconds, 20);
  });

  test('片头片尾跳过秒数限制在 0–120 且旧数据按 0 处理', () async {
    const settings = PlaybackSettings();
    expect(settings.copyWith(introSkipSeconds: -5).introSkipSeconds, 0);
    expect(settings.copyWith(introSkipSeconds: 999).introSkipSeconds, 120);
    expect(settings.copyWith(outroSkipSeconds: 30).outroSkipSeconds, 30);

    final legacy = PlaybackSettings.fromJson({'speed': 1.25});
    expect(legacy, isNotNull);
    expect(legacy!.introSkipSeconds, 0);
    expect(legacy.outroSkipSeconds, 0);

    final invalid = PlaybackSettings.fromJson({
      'speed': 1.0,
      'introSkipSeconds': 'ten',
      'outroSkipSeconds': -20,
    });
    expect(invalid, isNotNull);
    expect(invalid!.introSkipSeconds, 0);
    expect(invalid.outroSkipSeconds, 0);
  });

  test('坏数据回退默认设置', () async {
    final store = MemoryKeyValueStore({
      'chisa.playbackSettings.v1': '{"speed": 9}',
    });
    final container = ProviderContainer(
      overrides: [keyValueStoreProvider.overrideWithValue(store)],
    );
    addTearDown(container.dispose);

    container.read(playbackSettingsProvider);
    await _flush();

    final restored = container.read(playbackSettingsProvider);
    expect(restored.preferredQuality, isNull);
    expect(restored.speed, 1.0);
  });

  test('默认画质选择：命中、向上/向下就近与自动档', () {
    const qualities = [720, 1080];
    expect(pickPreferredQuality(qualities, 1080), 1080);
    expect(pickPreferredQuality(qualities, 720), 720);
    // 1080 不可用时退到不高于它的最高档。
    expect(pickPreferredQuality(const [480, 720], 1080), 720);
    // 只有更高档时退到最低可用档。
    expect(pickPreferredQuality(const [1080], 720), 1080);
    // 自动档保持 ≤720 的最高档。
    expect(pickPreferredQuality(const [480, 720, 1080], null), 720);
  });

  testWidgets('播放设置里的片头 / 片尾跳过选项会持久化', (tester) async {
    final store = MemoryKeyValueStore();
    final container = ProviderContainer(
      overrides: [keyValueStoreProvider.overrideWithValue(store)],
    );
    addTearDown(container.dispose);

    final router = GoRouter(
      initialLocation: '/profile',
      routes: [
        GoRoute(
          path: '/profile',
          builder: (context, state) => const ProfileSettingsPage(),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          theme: AppTheme.dark(),
          locale: const Locale('zh', 'Hant'),
          localizationsDelegates: const [
            AppStrings.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: AppStrings.supportedLocales,
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final introChip = find.byKey(const ValueKey('intro-skip-10'));
    await tester.scrollUntilVisible(
      introChip,
      400,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(introChip);
    await tester.pumpAndSettle();

    final outroChip = find.byKey(const ValueKey('outro-skip-20'));
    await tester.scrollUntilVisible(
      outroChip,
      400,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(outroChip);
    await tester.pumpAndSettle();

    final settings = container.read(playbackSettingsProvider);
    expect(settings.introSkipSeconds, 10);
    expect(settings.outroSkipSeconds, 20);
    expect(
      store.values['chisa.playbackSettings.v1'],
      contains('"introSkipSeconds":10'),
    );
    expect(
      store.values['chisa.playbackSettings.v1'],
      contains('"outroSkipSeconds":20'),
    );
  });
}

Future<void> _flush() => Future<void>.delayed(const Duration(milliseconds: 10));
