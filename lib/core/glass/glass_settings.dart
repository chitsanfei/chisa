import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers/storage_providers.dart';
import 'glass_tokens.dart';

/// 全局玻璃设置：厚度预设、降低透明度与实验室微调，选择会持久化到本机。
///
/// [blurSigma] / [refraction] 为空表示跟随预设；一旦在实验室里拖动滑杆，
/// 就会以具体数值覆盖所有玻璃材质对应的参数。
class GlassSettings {
  const GlassSettings({
    this.preset = GlassPreset.restrained,
    this.reduceTransparency = false,
    this.blurSigma,
    this.refraction,
  });

  static const double minBlurSigma = 0;
  static const double maxBlurSigma = 48;
  static const double minRefraction = 0;
  static const double maxRefraction = 6;

  final GlassPreset preset;
  final bool reduceTransparency;
  final double? blurSigma;
  final double? refraction;

  bool get hasCustomTuning => blurSigma != null || refraction != null;

  GlassSettings copyWith({
    GlassPreset? preset,
    bool? reduceTransparency,
    double? blurSigma,
    double? refraction,
  }) {
    return GlassSettings(
      preset: preset ?? this.preset,
      reduceTransparency: reduceTransparency ?? this.reduceTransparency,
      blurSigma: blurSigma ?? this.blurSigma,
      refraction: refraction ?? this.refraction,
    );
  }

  /// 清空实验室微调，回到当前预设的默认参数。
  GlassSettings withoutTuning() {
    return GlassSettings(
      preset: preset,
      reduceTransparency: reduceTransparency,
    );
  }

  Map<String, Object?> toJson() => {
    'preset': preset.name,
    'reduceTransparency': reduceTransparency,
    if (blurSigma != null) 'blurSigma': blurSigma,
    if (refraction != null) 'refraction': refraction,
  };

  static GlassSettings? fromJson(Object? value) {
    if (value is! Map) return null;
    final presetName = value['preset'];
    final preset = switch (presetName) {
      'jelly' => GlassPreset.jelly,
      'restrained' => GlassPreset.restrained,
      _ => null,
    };
    final reduce = value['reduceTransparency'];
    final blur = _validDouble(value['blurSigma'], minBlurSigma, maxBlurSigma);
    final refraction = _validDouble(
      value['refraction'],
      minRefraction,
      maxRefraction,
    );
    if (preset == null &&
        reduce is! bool &&
        blur == null &&
        refraction == null) {
      return null;
    }
    return GlassSettings(
      preset: preset ?? GlassPreset.restrained,
      reduceTransparency: reduce == true,
      blurSigma: blur,
      refraction: refraction,
    );
  }

  static double? _validDouble(Object? raw, double min, double max) {
    if (raw is! num) return null;
    final value = raw.toDouble();
    if (value.isNaN || value.isInfinite) return null;
    return value.clamp(min, max).toDouble();
  }

  static bool same(GlassSettings a, GlassSettings b) {
    return a.preset == b.preset &&
        a.reduceTransparency == b.reduceTransparency &&
        a.blurSigma == b.blurSigma &&
        a.refraction == b.refraction;
  }
}

class GlassSettingsNotifier extends Notifier<GlassSettings> {
  static const _key = 'chisa.glassSettings.v1';

  @override
  GlassSettings build() {
    _restore();
    return const GlassSettings();
  }

  Future<void> _restore() async {
    try {
      final raw = await ref.read(keyValueStoreProvider).read(_key);
      if (raw == null || raw.isEmpty) return;
      final restored = GlassSettings.fromJson(jsonDecode(raw));
      if (restored != null && !GlassSettings.same(restored, state)) {
        state = restored;
      }
    } catch (_) {
      // 坏数据或读取失败都保持默认设置。
    }
  }

  /// 切换预设会清空实验室微调，让预设参数立即生效。
  void setPreset(GlassPreset preset) {
    state = state.copyWith(preset: preset).withoutTuning();
    _persist();
  }

  void setReduceTransparency(bool value) {
    state = state.copyWith(reduceTransparency: value);
    _persist();
  }

  void setBlurSigma(double value) {
    state = state.copyWith(
      blurSigma: value
          .clamp(GlassSettings.minBlurSigma, GlassSettings.maxBlurSigma)
          .toDouble(),
    );
    _persist();
  }

  void setRefraction(double value) {
    state = state.copyWith(
      refraction: value
          .clamp(GlassSettings.minRefraction, GlassSettings.maxRefraction)
          .toDouble(),
    );
    _persist();
  }

  void resetTuning() {
    state = state.withoutTuning();
    _persist();
  }

  void _persist() {
    try {
      ref
          .read(keyValueStoreProvider)
          .write(_key, jsonEncode(state.toJson()))
          .catchError((_) {});
    } catch (_) {
      // 写盘失败只影响下次启动。
    }
  }
}

final glassSettingsProvider =
    NotifierProvider<GlassSettingsNotifier, GlassSettings>(
      GlassSettingsNotifier.new,
    );
