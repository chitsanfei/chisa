import 'package:chisa/app/chisa_app.dart';
import 'package:chisa/app/router.dart';
import 'package:chisa/data/providers/favorite_providers.dart';
import 'package:chisa/data/providers/home_providers.dart';
import 'package:chisa/data/providers/storage_providers.dart';
import 'package:chisa/data/repositories/local_favorite_repository.dart';
import 'package:chisa/data/repositories/mock_home_repository.dart';
import 'package:chisa/domain/entities/film.dart';
import 'package:chisa/features/age_gate/age_gate_controller.dart';
import 'package:chisa/shared/widgets/glass_pill.dart';
import 'package:chisa/shared/widgets/poster_card.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/memory_key_value_store.dart';

void main() {
  testWidgets('Pressable / PosterCard / GlassPill 暴露按钮语义', (tester) async {
    final semantics = tester.ensureSemantics();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              PosterCard(
                film: const Film(
                  id: '1',
                  title: '影片 1',
                  tags: [],
                  durationMinutes: 10,
                  artworkSeed: 1,
                ),
                width: 132,
                showFavorite: false,
                onTap: () {},
              ),
              GlassPill(label: '科幻', onTap: () {}),
            ],
          ),
        ),
      ),
    );

    expect(
      tester.getSemantics(find.byType(PosterCard)),
      isSemantics(
        label: '影片 1',
        hint: '查看详情',
        isButton: true,
        hasTapAction: true,
      ),
    );
    expect(
      tester.getSemantics(find.byType(GlassPill)),
      isSemantics(label: '科幻', isButton: true, hasTapAction: true),
    );
    semantics.dispose();
  });

  for (final scale in const [1.3, 2.0]) {
    testWidgets('主要页面在 ${scale}x 字号下不溢出', (tester) async {
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      appRouter.go('/');

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            keyValueStoreProvider.overrideWithValue(
              MemoryKeyValueStore({ageGateStorageKey: 'true'}),
            ),
            homeRepositoryProvider.overrideWithValue(
              const MockHomeRepository(),
            ),
            favoriteRepositoryProvider.overrideWithValue(
              LocalFavoriteRepository(store: MemoryKeyValueStore()),
            ),
          ],
          child: const ChisaApp(),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: '首页');

      await tester.tap(find.text('發現'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: '发现页');

      await tester.tap(find.text('收藏'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: '收藏页');

      await tester.tap(find.text('我的'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: '我的页顶部');

      final scrollable = find.byType(Scrollable).first;
      await tester.drag(scrollable, const Offset(0, -1400));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: '我的页底部');
    });
  }
}
