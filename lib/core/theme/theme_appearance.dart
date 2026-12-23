import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers/storage_providers.dart';

/// 外观增强选项：AMOLED 纯黑与 Material You 动态取色，选择会持久化到本机。
class ThemeAppearance {
  const ThemeAppearance({
    this.amoledBlack = false,
    this.dynamicColor = false,
  });

  final bool amoledBlack;
  final bool dynamicColor;

  ThemeAppearance copyWith({bool? amoledBlack, bool? dynamicColor}) {
    return ThemeAppearance(
      amoledBlack: amoledBlack ?? this.amoledBlack,
      dynamicColor: dynamicColor ?? this.dynamicColor,
    );
  }

  Map<String, Object?> toJson() => {
    'amoledBlack': amoledBlack,
    'dynamicColor': dynamicColor,
  };

  static ThemeAppearance? fromJson(Object? value) {
    if (value is! Map) return null;
    final amoled = value['amoledBlack'];
    final dynamicColor = value['dynamicColor'];
    if (amoled is! bool && dynamicColor is! bool) return null;
    return ThemeAppearance(
      amoledBlack: amoled == true,
      dynamicColor: dynamicColor == true,
    );
  }

  static bool same(ThemeAppearance a, ThemeAppearance b) {
    return a.amoledBlack == b.amoledBlack &&
        a.dynamicColor == b.dynamicColor;
  }
}

class ThemeAppearanceNotifier extends Notifier<ThemeAppearance> {
  static const _key = 'chisa.themeAppearance.v1';

  @override
  ThemeAppearance build() {
    _restore();
    return const ThemeAppearance();
  }

  Future<void> _restore() async {
    try {
      final raw = await ref.read(keyValueStoreProvider).read(_key);
      if (raw == null || raw.isEmpty) return;
      final restored = ThemeAppearance.fromJson(jsonDecode(raw));
      if (restored != null && !ThemeAppearance.same(restored, state)) {
        state = restored;
      }
    } catch (_) {
      // 坏数据或读取失败都保持默认外观。
    }
  }

  void setAmoledBlack(bool value) {
    state = state.copyWith(amoledBlack: value);
    _persist();
  }

  void setDynamicColor(bool value) {
    state = state.copyWith(dynamicColor: value);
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

final themeAppearanceProvider =
    NotifierProvider<ThemeAppearanceNotifier, ThemeAppearance>(
      ThemeAppearanceNotifier.new,
    );
