import 'dart:async';

import 'package:chisa/core/app_info/app_info.dart';
import 'package:chisa/core/app_info/update_checker.dart';
import 'package:chisa/core/i18n/app_strings.dart';
import 'package:chisa/core/theme/app_theme.dart';
import 'package:chisa/data/providers/storage_providers.dart';
import 'package:chisa/features/about/presentation/about_page.dart';
import 'package:chisa/features/profile/presentation/profile_page.dart';
import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../support/memory_key_value_store.dart';

void main() {
  testWidgets('关于页展示版本信息，检查更新显示已是最新', (tester) async {
    final checker = _FakeUpdateChecker(
      (current) async => const UpdateCheckResult(
        currentVersion: '0.1.0',
        latestVersion: '0.1.0',
        hasUpdate: false,
        releaseUrl: 'https://github.com/chitsanfei/chisa/releases',
        releaseNotes: '',
      ),
    );
    final container = _container(checker);
    addTearDown(container.dispose);

    await tester.pumpWidget(_wrap(container, const AboutPage()));
    await tester.pumpAndSettle();

    expect(find.text('關於 chisa'), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const Key('about-version-value'))).data,
      '0.1.0 (build 7)',
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('about-repository-value'))).data,
      'github.com/chitsanfei/chisa',
    );
    expect(find.byKey(const Key('check-update-button')), findsOneWidget);

    await tester.tap(find.byKey(const Key('check-update-button')));
    await tester.pumpAndSettle();

    expect(checker.currentVersions, ['0.1.0']);
    expect(find.byKey(const Key('update-up-to-date')), findsOneWidget);
    expect(find.text('已是最新版本（0.1.0）'), findsOneWidget);
    expect(find.byKey(const Key('update-available')), findsNothing);
  });

  testWidgets('发现新版本时展示版本、更新说明并可复查链接', (tester) async {
    const url = 'https://github.com/chitsanfei/chisa/releases/tag/v0.2.0';
    final checker = _FakeUpdateChecker(
      (current) async => const UpdateCheckResult(
        currentVersion: '0.1.0',
        latestVersion: '0.2.0',
        hasUpdate: true,
        releaseUrl: url,
        releaseNotes: '新增關於頁\n修正播放器手勢',
      ),
    );
    final container = _container(checker);
    addTearDown(container.dispose);

    String? copied;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String?;
          }
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null),
    );

    await tester.pumpWidget(_wrap(container, const AboutPage()));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('check-update-button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('update-available')), findsOneWidget);
    expect(find.text('發現新版本 0.2.0'), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const Key('update-current-version'))).data,
      '0.1.0',
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('update-latest-version'))).data,
      '0.2.0',
    );
    expect(find.text('新增關於頁\n修正播放器手勢'), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const Key('update-release-url'))).data,
      url,
    );

    final copy = find.byKey(const Key('copy-update-link'));
    await tester.scrollUntilVisible(
      copy,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(copy);
    await tester.pumpAndSettle();
    expect(copied, url);
    expect(find.text('已複製更新連結'), findsOneWidget);
  });

  testWidgets('检查更新中禁用按钮，失败后重试可恢复', (tester) async {
    final completer = Completer<UpdateCheckResult>();
    var attempts = 0;
    final checker = _FakeUpdateChecker((current) {
      attempts++;
      if (attempts == 1) return completer.future;
      return Future.value(
        const UpdateCheckResult(
          currentVersion: '0.1.0',
          latestVersion: '0.1.0',
          hasUpdate: false,
          releaseUrl: 'https://github.com/chitsanfei/chisa/releases',
          releaseNotes: '',
        ),
      );
    });
    final container = _container(checker);
    addTearDown(container.dispose);

    await tester.pumpWidget(_wrap(container, const AboutPage()));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('check-update-button')));
    await tester.pump();
    final button = tester.widget<FilledButton>(
      find.byKey(const Key('check-update-button')),
    );
    expect(button.onPressed, isNull);
    expect(find.byKey(const Key('update-status-text')), findsOneWidget);
    expect(find.text('正在檢查更新…'), findsWidgets);
    await tester.tap(find.byKey(const Key('check-update-button')));
    await tester.pump();
    expect(attempts, 1);

    completer.completeError(StateError('network down'));
    await tester.pumpAndSettle();
    expect(find.text('檢查更新失敗，請稍後重試'), findsOneWidget);
    expect(find.byKey(const Key('update-available')), findsNothing);
    expect(find.byKey(const Key('update-up-to-date')), findsNothing);

    await tester.tap(find.byKey(const Key('check-update-button')));
    await tester.pumpAndSettle();
    expect(attempts, 2);
    expect(find.byKey(const Key('update-up-to-date')), findsOneWidget);
    expect(find.text('檢查更新失敗，請稍後重試'), findsNothing);
  });

  testWidgets('开源授权入口打开许可证页面', (tester) async {
    final checker = _FakeUpdateChecker(
      (current) async => throw StateError('not called'),
    );
    final container = _container(checker);
    addTearDown(container.dispose);

    await tester.pumpWidget(_wrap(container, const AboutPage()));
    await tester.pumpAndSettle();

    final licenses = find.byKey(const Key('about-licenses'));
    await tester.scrollUntilVisible(
      licenses,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(licenses);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(LicensePage), findsOneWidget);
  });

  testWidgets('从我的页面进入关于页', (tester) async {
    final checker = _FakeUpdateChecker(
      (current) async => const UpdateCheckResult(
        currentVersion: '0.1.0',
        latestVersion: '0.1.0',
        hasUpdate: false,
        releaseUrl: 'https://github.com/chitsanfei/chisa/releases',
        releaseNotes: '',
      ),
    );
    final container = _container(checker);
    addTearDown(container.dispose);
    final router = GoRouter(
      initialLocation: '/profile',
      routes: [
        GoRoute(
          path: '/profile',
          builder: (context, state) => const Scaffold(body: ProfilePage()),
        ),
        GoRoute(path: '/about', builder: (context, state) => const AboutPage()),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(_wrapRouter(container, router));
    await tester.pumpAndSettle();

    final entry = find.byKey(const Key('about-page-entry'));
    await tester.scrollUntilVisible(
      entry,
      400,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(entry);
    await tester.pumpAndSettle();

    expect(find.byType(AboutPage), findsOneWidget);
    expect(find.text('關於 chisa'), findsOneWidget);
    expect(find.text('0.1.0 (build 7)'), findsOneWidget);
  });

  testWidgets('关于页在 2.0 倍字体和窄屏下不溢出', (tester) async {
    final checker = _FakeUpdateChecker(
      (current) async => const UpdateCheckResult(
        currentVersion: '0.1.0',
        latestVersion: '0.2.0',
        hasUpdate: true,
        releaseUrl: 'https://github.com/chitsanfei/chisa/releases/tag/v0.2.0',
        releaseNotes: '這是一段比較長的更新說明，用來確認在大字體下也能正常換行顯示。',
      ),
    );
    final container = _container(checker);
    addTearDown(container.dispose);
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(_wrapScaled(container, const AboutPage()));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    final button = find.byKey(const Key('check-update-button'));
    await tester.scrollUntilVisible(
      button,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('update-available')), findsOneWidget);

    await tester.scrollUntilVisible(
      find.byKey(const Key('about-licenses')),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}

ProviderContainer _container(UpdateChecker checker) {
  return ProviderContainer(
    overrides: [
      keyValueStoreProvider.overrideWithValue(MemoryKeyValueStore()),
      appInfoProvider.overrideWith(
        (ref) async => const AppInfo(version: '0.1.0', buildNumber: '7'),
      ),
      updateCheckerProvider.overrideWithValue(checker),
    ],
  );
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

Widget _wrapScaled(ProviderContainer container, Widget home) {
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
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: const TextScaler.linear(2.0)),
        child: child!,
      ),
      home: home,
    ),
  );
}

Widget _wrapRouter(ProviderContainer container, GoRouter router) {
  return UncontrolledProviderScope(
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
  );
}

class _FakeUpdateChecker implements UpdateChecker {
  _FakeUpdateChecker(this._handler);

  final Future<UpdateCheckResult> Function(String currentVersion) _handler;
  final List<String> currentVersions = [];

  @override
  Future<UpdateCheckResult> check(String currentVersion) {
    currentVersions.add(currentVersion);
    return _handler(currentVersion);
  }
}
