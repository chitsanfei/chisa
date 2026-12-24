import 'package:chisa/app/chisa_app.dart';
import 'package:chisa/app/router.dart';
import 'package:chisa/data/providers/download_providers.dart';
import 'package:chisa/data/providers/favorite_providers.dart';
import 'package:chisa/data/providers/home_providers.dart';
import 'package:chisa/data/providers/storage_providers.dart';
import 'package:chisa/data/providers/storage_usage_providers.dart';
import 'package:chisa/data/repositories/local_favorite_repository.dart';
import 'package:chisa/data/repositories/mock_home_repository.dart';
import 'package:chisa/features/about/presentation/about_page.dart';
import 'package:chisa/features/age_gate/age_gate_controller.dart';
import 'package:chisa/features/profile/presentation/profile_page.dart';
import 'package:chisa/features/profile/presentation/profile_settings_page.dart';
import 'package:chisa/features/profile/presentation/profile_storage_page.dart';
import 'package:chisa/features/stats/presentation/watch_stats_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/memory_key_value_store.dart';

void main() {
  testWidgets('「我的」是一级入口，设置 / 缓存 / 统计 / 关于都进入二级页', (tester) async {
    final store = MemoryKeyValueStore({ageGateStorageKey: 'true'});
    await _pumpApp(tester, store);

    await tester.tap(find.byIcon(Icons.person_outline_rounded));
    await tester.pumpAndSettle();

    expect(find.byType(ProfilePage), findsOneWidget);
    expect(find.byKey(const Key('watch-stats-entry')), findsOneWidget);
    expect(find.byKey(const Key('settings-entry')), findsOneWidget);
    expect(find.byKey(const Key('storage-entry')), findsOneWidget);
    expect(find.byKey(const Key('about-page-entry')), findsOneWidget);
    // 原设置开关不再直接堆在「我的」首页。
    expect(find.byKey(const ValueKey('amoled-theme-switch')), findsNothing);
    expect(find.text('語言'), findsNothing);

    await tester.tap(find.byKey(const Key('settings-entry')));
    await tester.pumpAndSettle();
    expect(find.byType(ProfileSettingsPage), findsOneWidget);
    expect(find.text('語言'), findsWidgets);
    expect(find.text('外觀'), findsOneWidget);
    final settingsScrollable = find.byType(Scrollable).last;
    final introChip = find.byKey(const ValueKey('intro-skip-10'));
    await tester.scrollUntilVisible(
      introChip,
      400,
      scrollable: settingsScrollable,
    );
    await tester.pumpAndSettle();
    expect(find.text('播放'), findsOneWidget);
    expect(find.byKey(const ValueKey('amoled-theme-switch')), findsOneWidget);
    expect(find.byKey(const ValueKey('dynamic-color-switch')), findsOneWidget);
    expect(introChip, findsOneWidget);
    final outroChip = find.byKey(const ValueKey('outro-skip-20'));
    await tester.scrollUntilVisible(
      outroChip,
      400,
      scrollable: settingsScrollable,
    );
    await tester.pumpAndSettle();
    expect(outroChip, findsOneWidget);
    await tester.drag(find.byType(ListView).last, const Offset(0, 1200));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.arrow_back_rounded).first);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('storage-entry')));
    await tester.pumpAndSettle();
    expect(find.byType(ProfileStoragePage), findsOneWidget);
    expect(find.text('儲存佔用'), findsOneWidget);
    expect(find.text('圖片快取'), findsOneWidget);
    expect(find.text('回應快取'), findsOneWidget);
    expect(find.text('離線下載'), findsOneWidget);
    expect(find.byKey(const ValueKey('wifi-only-switch')), findsOneWidget);
    expect(find.byKey(const ValueKey('profile-manage-downloads')), findsOneWidget);
    expect(find.byKey(const ValueKey('profile-clear-caches')), findsOneWidget);

    // Wi-Fi-only 仍写回原来的偏好键。
    expect(tester.widget<Switch>(find.byKey(const ValueKey('wifi-only-switch'))).value, isTrue);
    await tester.tap(find.byKey(const ValueKey('wifi-only-switch')));
    await tester.pumpAndSettle();
    expect(store.values[DownloadWifiOnlyNotifier.storageKey], 'false');

    await tester.tap(find.byIcon(Icons.arrow_back_rounded).first);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('watch-stats-entry')));
    await tester.pumpAndSettle();
    expect(find.byType(WatchStatsPage), findsOneWidget);
    await tester.tap(find.byIcon(Icons.arrow_back_rounded).first);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('about-page-entry')));
    await tester.pumpAndSettle();
    expect(find.byType(AboutPage), findsOneWidget);
  });

  testWidgets('设置二级页在英文与日文下分组标题和返回都可用', (tester) async {
    final store = MemoryKeyValueStore({ageGateStorageKey: 'true'});
    await _pumpApp(tester, store, width: 1170, height: 2532, dpr: 3);

    await tester.tap(find.byIcon(Icons.person_outline_rounded));
    await tester.pumpAndSettle();
    expect(find.text('本地快取'), findsOneWidget);
    await tester.tap(find.byKey(const Key('settings-entry')));
    await tester.pumpAndSettle();

    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    expect(find.text('Language'), findsWidgets);
    expect(find.text('Appearance'), findsOneWidget);
    final settingsScrollable = find.byType(Scrollable).last;
    await tester.scrollUntilVisible(
      find.text('Playback'),
      400,
      scrollable: settingsScrollable,
    );
    await tester.pumpAndSettle();
    expect(find.text('Playback'), findsOneWidget);
    await tester.drag(find.byType(ListView).last, const Offset(0, 1200));
    await tester.pumpAndSettle();

    await tester.tap(find.text('日本語'));
    await tester.pumpAndSettle();
    expect(find.text('言語'), findsWidgets);
    expect(find.text('外観'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('再生'),
      400,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    expect(find.text('再生'), findsOneWidget);
    await tester.drag(find.byType(ListView).last, const Offset(0, 1600));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.arrow_back_rounded).first);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('storage-entry')), findsOneWidget);
    expect(find.text('ローカルキャッシュ'), findsOneWidget);
    expect(find.text('マイ'), findsWidgets);
  });
}

Future<void> _pumpApp(
  WidgetTester tester,
  MemoryKeyValueStore store, {
  double width = 1170,
  double height = 2532,
  double dpr = 3,
}) async {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = dpr;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  appRouter.go('/');

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        keyValueStoreProvider.overrideWithValue(store),
        homeRepositoryProvider.overrideWithValue(const MockHomeRepository()),
        favoriteRepositoryProvider.overrideWithValue(
          LocalFavoriteRepository(store: MemoryKeyValueStore()),
        ),
        storageUsageProvider.overrideWith(
          (ref) async => const StorageUsage(
            imageBytes: 1024 * 1024,
            responseBytes: 2048,
            downloadBytes: 5000,
          ),
        ),
      ],
      child: const ChisaApp(),
    ),
  );
  await tester.pumpAndSettle();
}