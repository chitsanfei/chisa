import 'package:chisa/core/glass/glass_settings.dart';
import 'package:chisa/core/glass/glass_tokens.dart';
import 'package:chisa/data/providers/storage_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/memory_key_value_store.dart';

void main() {
  test('玻璃预设与降低透明度会持久化并在重启后恢复', () async {
    final store = MemoryKeyValueStore();
    final first = ProviderContainer(
      overrides: [keyValueStoreProvider.overrideWithValue(store)],
    );
    addTearDown(first.dispose);

    expect(first.read(glassSettingsProvider).preset, GlassPreset.restrained);
    first.read(glassSettingsProvider.notifier).setPreset(GlassPreset.jelly);
    first.read(glassSettingsProvider.notifier).setReduceTransparency(true);
    await _flush();

    final second = ProviderContainer(
      overrides: [keyValueStoreProvider.overrideWithValue(store)],
    );
    addTearDown(second.dispose);
    second.read(glassSettingsProvider);
    await _flush();

    final restored = second.read(glassSettingsProvider);
    expect(restored.preset, GlassPreset.jelly);
    expect(restored.reduceTransparency, isTrue);
  });

  test('坏数据回退默认设置', () async {
    final store = MemoryKeyValueStore({'chisa.glassSettings.v1': '{not-json'});
    final container = ProviderContainer(
      overrides: [keyValueStoreProvider.overrideWithValue(store)],
    );
    addTearDown(container.dispose);

    container.read(glassSettingsProvider);
    await _flush();

    expect(
      container.read(glassSettingsProvider).preset,
      GlassPreset.restrained,
    );
  });

  test('实验室 blur / refraction 微调会持久化、夹紧并可在重启后恢复', () async {
    final store = MemoryKeyValueStore();
    final first = ProviderContainer(
      overrides: [keyValueStoreProvider.overrideWithValue(store)],
    );
    addTearDown(first.dispose);

    final notifier = first.read(glassSettingsProvider.notifier);
    notifier.setBlurSigma(30);
    notifier.setRefraction(3.7);
    await _flush();

    final saved = first.read(glassSettingsProvider);
    expect(saved.blurSigma, 30);
    expect(saved.refraction, 3.7);
    expect(saved.hasCustomTuning, isTrue);

    final second = ProviderContainer(
      overrides: [keyValueStoreProvider.overrideWithValue(store)],
    );
    addTearDown(second.dispose);
    second.read(glassSettingsProvider);
    await _flush();

    final restored = second.read(glassSettingsProvider);
    expect(restored.blurSigma, 30);
    expect(restored.refraction, 3.7);

    // 超出范围的值被夹紧。
    notifier.setBlurSigma(999);
    notifier.setRefraction(-4);
    expect(
      first.read(glassSettingsProvider).blurSigma,
      GlassSettings.maxBlurSigma,
    );
    expect(
      first.read(glassSettingsProvider).refraction,
      GlassSettings.minRefraction,
    );
  });

  test('重设微调与切换预设都会回到预设参数', () async {
    final container = ProviderContainer(
      overrides: [
        keyValueStoreProvider.overrideWithValue(MemoryKeyValueStore()),
      ],
    );
    addTearDown(container.dispose);

    final notifier = container.read(glassSettingsProvider.notifier);
    notifier.setBlurSigma(12);
    notifier.setRefraction(4.2);
    expect(container.read(glassSettingsProvider).hasCustomTuning, isTrue);

    notifier.resetTuning();
    expect(container.read(glassSettingsProvider).hasCustomTuning, isFalse);
    expect(
      container.read(glassSettingsProvider).preset,
      GlassPreset.restrained,
    );

    notifier.setBlurSigma(6);
    notifier.setPreset(GlassPreset.jelly);
    final state = container.read(glassSettingsProvider);
    expect(state.preset, GlassPreset.jelly);
    expect(state.hasCustomTuning, isFalse);

    notifier.setRefraction(2.5);
    notifier.setPreset(GlassPreset.restrained);
    final switched = container.read(glassSettingsProvider);
    expect(switched.preset, GlassPreset.restrained);
    expect(switched.hasCustomTuning, isFalse);
  });

  test('GlassTokens.resolve 支持 blur / refraction 覆盖', () {
    final defaults = GlassTokens.resolve(
      GlassMaterial.regular,
      GlassPreset.restrained,
    );
    expect(defaults.blurSigma, 18);
    expect(defaults.refraction, 1.6);

    final tuned = GlassTokens.resolve(
      GlassMaterial.regular,
      GlassPreset.restrained,
      blurSigma: 32,
      refraction: 4.5,
    );
    expect(tuned.blurSigma, 32);
    expect(tuned.refraction, 4.5);
    // 其他参数保持预设推导值。
    expect(tuned.dispersion, defaults.dispersion);
    expect(tuned.rimWidth, defaults.rimWidth);

    final thickness = GlassTokens.resolve(
      GlassMaterial.thick,
      GlassPreset.jelly,
      refraction: 5,
    );
    expect(thickness.refraction, 5);
    expect(thickness.blurSigma, 24);
  });
}

Future<void> _flush() => Future<void>.delayed(const Duration(milliseconds: 10));
