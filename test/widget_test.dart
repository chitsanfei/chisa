import 'dart:ui' as ui;

import 'package:chisa/app/chisa_app.dart';
import 'package:chisa/core/glass/glass_tokens.dart';
import 'package:chisa/data/providers/favorite_providers.dart';
import 'package:chisa/data/providers/home_providers.dart';
import 'package:chisa/data/providers/storage_providers.dart';
import 'package:chisa/data/repositories/local_favorite_repository.dart';
import 'package:chisa/data/repositories/mock_home_repository.dart';
import 'package:chisa/features/age_gate/age_gate_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/widgets.dart' show Scrollable;
import 'package:flutter_test/flutter_test.dart';

import 'support/memory_key_value_store.dart';

void main() {
  test('glass shader compiles and loads', () async {
    final program = await ui.FragmentProgram.fromAsset('shaders/glass.frag');
    expect(program, isNotNull);
  });

  testWidgets('shell renders home tab', (tester) async {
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
    expect(find.text('首頁'), findsOneWidget);
    // 底部导航占位后首屏更矮，先滚动到第一条泳道再断言。
    await tester.drag(
      find.byType(Scrollable).first,
      const Offset(0, -160),
    );
    await tester.pumpAndSettle();
    // mock 自带的继续观看泳道不直接展示（头图按钮仍可能写「继续观看」）。
    expect(find.text('本周热门'), findsOneWidget);
  });

  test('jelly preset refracts more than restrained', () {
    final restrained = GlassTokens.resolve(
      GlassMaterial.regular,
      GlassPreset.restrained,
    );
    final jelly = GlassTokens.resolve(GlassMaterial.regular, GlassPreset.jelly);

    expect(jelly.refraction, greaterThan(restrained.refraction));
    expect(jelly.dispersion, greaterThan(restrained.dispersion));
  });
}
