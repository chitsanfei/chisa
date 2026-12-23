import 'dart:convert';
import 'dart:typed_data';

import 'package:chisa/core/i18n/app_strings.dart';
import 'package:chisa/core/share/watch_card_share.dart';
import 'package:chisa/core/theme/app_theme.dart';
import 'package:chisa/data/providers/storage_providers.dart';
import 'package:chisa/data/providers/watch_stats_providers.dart';
import 'package:chisa/data/repositories/local_watch_stats_repository.dart';
import 'package:chisa/domain/entities/watch_stats.dart';
import 'package:chisa/features/profile/presentation/profile_page.dart';
import 'package:chisa/features/stats/presentation/watch_stats_page.dart';
import 'package:chisa/features/stats/presentation/widgets/watch_card.dart';
import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../support/memory_key_value_store.dart';

class _FakeWatchCardShareService implements WatchCardShareService {
  int calls = 0;
  Uint8List? bytes;
  String? text;

  @override
  Future<void> shareCard({
    required Uint8List pngBytes,
    required String text,
  }) async {
    calls++;
    bytes = pngBytes;
    this.text = text;
  }
}

WatchStatsData _sampleData() {
  var data = WatchStatsData.empty;
  data = data.add(
    category: '奇幻',
    seconds: 5400,
    at: DateTime(2026, 12, 14, 12),
  );
  data = data.add(
    category: '奇幻',
    seconds: 1800,
    at: DateTime(2026, 12, 16, 12),
  );
  data = data.add(
    category: '校園',
    seconds: 1800,
    at: DateTime(2026, 12, 16, 20),
  );
  // 上周记录不应计入本周。
  data = data.add(
    category: '懸疑',
    seconds: 3600,
    at: DateTime(2026, 12, 13, 20),
  );
  return data;
}

final _now = DateTime(2026, 12, 16, 20);

void main() {
  testWidgets('统计页显示本周时长与类型分布，分享按钮导出卡片 PNG', (tester) async {
    final store = MemoryKeyValueStore({
      watchStatsStorageKey: jsonEncode(_sampleData().toJson()),
    });
    final share = _FakeWatchCardShareService();
    final container = ProviderContainer(
      overrides: [
        keyValueStoreProvider.overrideWithValue(store),
        watchStatsClockProvider.overrideWithValue(() => _now),
        watchCardShareServiceProvider.overrideWithValue(share),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(_wrap(container, const WatchStatsPage()));
    await tester.pumpAndSettle();

    expect(find.text('觀看統計'), findsOneWidget);
    expect(find.text('2 小時 30 分'), findsNWidgets(2));
    expect(find.text('奇幻'), findsNWidgets(2));
    expect(find.text('80%'), findsNWidgets(2));
    expect(find.text('校園'), findsNWidgets(2));
    expect(find.text('20%'), findsNWidgets(2));
    expect(find.text('懸疑'), findsNothing);
    expect(find.byType(WatchCard), findsOneWidget);
    expect(find.text('12.14 – 12.20'), findsNWidgets(2));

    await tester.drag(find.byType(ListView), const Offset(0, -600));
    await tester.pumpAndSettle();
    final shareFinder = find.byKey(const Key('share-watch-card'));
    await tester.ensureVisible(shareFinder);
    await tester.pumpAndSettle();
    await tester.tap(shareFinder);
    await tester.pump();
    await tester.runAsync(() async {
      for (var i = 0; i < 80 && share.calls == 0; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 25));
      }
    });
    await tester.pumpAndSettle();

    expect(share.calls, 1);
    final bytes = share.bytes;
    expect(bytes, isNotNull);
    expect(bytes!.length, greaterThan(1000));
    expect(
      bytes.sublist(0, 8),
      [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A],
    );
    expect(share.text, contains('本週在 chisa 觀看了 2 小時 30 分'));
    expect(share.text, contains('最常看 奇幻'));
  });

  testWidgets('本周无记录时显示空态且不提供分享按钮', (tester) async {
    final container = ProviderContainer(
      overrides: [
        keyValueStoreProvider.overrideWithValue(MemoryKeyValueStore()),
        watchStatsClockProvider.overrideWithValue(() => _now),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(_wrap(container, const WatchStatsPage()));
    await tester.pumpAndSettle();

    expect(find.text('本週還沒有觀看記錄'), findsOneWidget);
    expect(find.byType(WatchCard), findsNothing);
    expect(find.byKey(const Key('share-watch-card')), findsNothing);
  });

  testWidgets('统计页在 2.0x 字号下不溢出', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    final store = MemoryKeyValueStore({
      watchStatsStorageKey: jsonEncode(_sampleData().toJson()),
    });
    final container = ProviderContainer(
      overrides: [
        keyValueStoreProvider.overrideWithValue(store),
        watchStatsClockProvider.overrideWithValue(() => _now),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(_wrap(container, const WatchStatsPage()));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.drag(find.byType(ListView), const Offset(0, -900));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('share-watch-card')), findsOneWidget);
  });

  testWidgets('从「我的」点击观看统计入口进入统计页', (tester) async {
    final container = ProviderContainer(
      overrides: [
        keyValueStoreProvider.overrideWithValue(MemoryKeyValueStore()),
        watchStatsClockProvider.overrideWithValue(() => _now),
      ],
    );
    addTearDown(container.dispose);

    final router = GoRouter(
      initialLocation: '/profile',
      routes: [
        GoRoute(
          path: '/profile',
          builder: (context, state) =>
              const Scaffold(body: ProfilePage()),
        ),
        GoRoute(
          path: '/stats',
          builder: (context, state) => const WatchStatsPage(),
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

    final entry = find.byKey(const Key('watch-stats-entry'));
    expect(entry, findsOneWidget);
    await tester.ensureVisible(entry);
    await tester.pumpAndSettle();
    await tester.tap(entry);
    await tester.pumpAndSettle();

    expect(find.byType(WatchStatsPage), findsOneWidget);
    expect(find.text('觀看統計'), findsOneWidget);
  });
}

Widget _wrap(ProviderContainer container, Widget home) {
  return UncontrolledProviderScope(
    container: container,
    child: MaterialApp(
      theme: AppTheme.dark(),
      locale: const Locale('zh', 'Hant'),
      localizationsDelegates: const [
        AppStrings.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppStrings.supportedLocales,
      home: home,
    ),
  );
}
