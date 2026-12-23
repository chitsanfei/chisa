import 'package:chisa/core/glass/glass_settings.dart';
import 'package:chisa/core/glass/glass_surface.dart';
import 'package:chisa/core/glass/glass_tokens.dart';
import 'package:chisa/core/i18n/app_strings.dart';
import 'package:chisa/core/theme/app_theme.dart';
import 'package:chisa/data/providers/storage_providers.dart';
import 'package:chisa/features/profile/presentation/widgets/glass_lab.dart';
import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/memory_key_value_store.dart';

void main() {
  testWidgets('玻璃参数实验室：滑杆实时更新设置与预览，可重设', (tester) async {
    final store = MemoryKeyValueStore();
    final container = ProviderContainer(
      overrides: [keyValueStoreProvider.overrideWithValue(store)],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(_wrap(container));
    await tester.pumpAndSettle();

    expect(find.text('玻璃參數實驗室'), findsOneWidget);
    expect(find.byType(GlassSurface), findsOneWidget);

    final blurFinder = find.byKey(const Key('glass-lab-blur-slider'));
    final refractionFinder = find.byKey(
      const Key('glass-lab-refraction-slider'),
    );
    expect(tester.widget<Slider>(blurFinder).value, 18);
    expect(tester.widget<Slider>(refractionFinder).value, closeTo(1.6, 1e-9));

    tester.widget<Slider>(blurFinder).onChanged!(30);
    await tester.pump();
    expect(container.read(glassSettingsProvider).blurSigma, 30);
    expect(tester.widget<Slider>(blurFinder).value, 30);
    expect(find.text('30'), findsOneWidget);
    expect(find.byType(GlassSurface), findsOneWidget);

    tester.widget<Slider>(refractionFinder).onChanged!(3.7);
    await tester.pump();
    expect(container.read(glassSettingsProvider).refraction, 3.7);
    expect(tester.widget<Slider>(refractionFinder).value, closeTo(3.7, 1e-9));
    expect(find.text('3.7'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 20));
    expect(store.values['chisa.glassSettings.v1'], contains('"blurSigma":30'));

    await tester.tap(find.text('重設為預設'));
    await tester.pumpAndSettle();

    final reset = container.read(glassSettingsProvider);
    expect(reset.hasCustomTuning, isFalse);
    expect(tester.widget<Slider>(blurFinder).value, 18);
    expect(tester.widget<Slider>(refractionFinder).value, closeTo(1.6, 1e-9));
  });

  testWidgets('切换预设后滑杆显示新预设的默认值', (tester) async {
    final container = ProviderContainer(
      overrides: [
        keyValueStoreProvider.overrideWithValue(MemoryKeyValueStore()),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(_wrap(container));
    await tester.pumpAndSettle();

    final refractionFinder = find.byKey(
      const Key('glass-lab-refraction-slider'),
    );
    tester.widget<Slider>(refractionFinder).onChanged!(4.0);
    await tester.pump();
    expect(tester.widget<Slider>(refractionFinder).value, closeTo(4.0, 1e-9));

    container.read(glassSettingsProvider.notifier).setPreset(GlassPreset.jelly);
    await tester.pumpAndSettle();

    expect(container.read(glassSettingsProvider).hasCustomTuning, isFalse);
    expect(tester.widget<Slider>(refractionFinder).value, closeTo(3.2, 1e-9));

    // 拖动滑杆的实时预览会应用到全站玻璃。
    expect(find.byType(GlassSurface), findsOneWidget);
  });
}

Widget _wrap(ProviderContainer container) {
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
      home: const Scaffold(body: SingleChildScrollView(child: GlassLab())),
    ),
  );
}
