import 'package:chisa/app/chisa_app.dart';
import 'package:chisa/app/router.dart';
import 'package:chisa/core/i18n/app_strings.dart';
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
  test('首页副标题按实际功能描述，其他页面的品牌副标题不受影响', () {
    final zh = AppStrings.forLanguage(AppLanguage.zhHant);
    final en = AppStrings.forLanguage(AppLanguage.en);
    final ja = AppStrings.forLanguage(AppLanguage.ja);

    expect(zh.homeTagline, 'hanime1 非官方客戶端');
    expect(en.homeTagline, 'Unofficial hanime1 client');
    expect(ja.homeTagline, 'hanime1 非公式クライアント');
    expect(zh.tagRoaming, '瀏覽標籤');
    expect(en.tagRoaming, 'Browse tags');
    expect(ja.tagRoaming, 'タグから探す');
    expect(zh.tagline, '私人放映廳');
    expect(en.tagline, 'Private screening room');
    expect(ja.tagline, 'プライベート上映室');
  });

  testWidgets('首页顶栏显示新的标题文案，标签区标题改为浏览标签', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    appRouter.go('/');

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          keyValueStoreProvider.overrideWithValue(
            MemoryKeyValueStore({ageGateStorageKey: 'true'}),
          ),
          homeRepositoryProvider.overrideWithValue(const MockHomeRepository()),
          favoriteRepositoryProvider.overrideWithValue(
            LocalFavoriteRepository(store: MemoryKeyValueStore()),
          ),
        ],
        child: const ChisaApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('chisa'), findsOneWidget);
    expect(find.text('hanime1 非官方客戶端'), findsOneWidget);
    expect(find.text('私人放映廳'), findsNothing);

    await tester.scrollUntilVisible(
      find.text('瀏覽標籤'),
      400,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(find.text('瀏覽標籤'), findsOneWidget);
    expect(find.text('標籤漫遊'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}