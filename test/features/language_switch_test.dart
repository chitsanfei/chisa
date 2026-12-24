import 'package:chisa/app/chisa_app.dart';
import 'package:chisa/app/router.dart';
import 'package:chisa/core/i18n/language_settings.dart';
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

void main() {
  testWidgets('设置页切换语言后主导航和页面文案立即切换并持久化', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    appRouter.go('/');

    final store = MemoryKeyValueStore({ageGateStorageKey: 'true'});

    await tester.pumpWidget(_app(store));
    await tester.pumpAndSettle();

    expect(find.text('首頁'), findsOneWidget);

    await tester.tap(find.text('我的'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('settings-entry')));
    await tester.pumpAndSettle();
    expect(find.text('語言'), findsWidgets);

    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();

    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Discover'), findsOneWidget);
    expect(find.text('Favorites'), findsOneWidget);
    expect(find.text('Me'), findsWidgets);
    expect(find.text('Language'), findsWidgets);
    expect(store.values[appLanguageStorageKey], 'en');

    await tester.tap(find.text('日本語'));
    await tester.pumpAndSettle();

    expect(find.text('ホーム'), findsOneWidget);
    expect(find.text('マイ'), findsWidgets);
    expect(find.text('言語'), findsWidgets);
    expect(store.values[appLanguageStorageKey], 'ja');
  });

  testWidgets('重启后按已存语言渲染界面', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    appRouter.go('/');

    final store = MemoryKeyValueStore({
      ageGateStorageKey: 'true',
      appLanguageStorageKey: 'en',
    });

    await tester.pumpWidget(_app(store));
    await tester.pumpAndSettle();

    expect(find.text('Home'), findsOneWidget);
    expect(find.text('首頁'), findsNothing);
  });
}

Widget _app(MemoryKeyValueStore store) {
  return ProviderScope(
    overrides: [
      keyValueStoreProvider.overrideWithValue(store),
      homeRepositoryProvider.overrideWithValue(const MockHomeRepository()),
      favoriteRepositoryProvider.overrideWithValue(
        LocalFavoriteRepository(store: MemoryKeyValueStore()),
      ),
    ],
    child: const ChisaApp(),
  );
}
