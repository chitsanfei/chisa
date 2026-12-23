import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers/storage_providers.dart';

/// 外观模式：跟随系统 / 深色 / 浅色，选择会持久化到本机。
class AppThemeModeNotifier extends Notifier<ThemeMode> {
  static const _key = 'chisa.themeMode.v1';

  @override
  ThemeMode build() {
    _restore();
    return ThemeMode.system;
  }

  Future<void> _restore() async {
    try {
      final raw = await ref.read(keyValueStoreProvider).read(_key);
      final restored = _decode(raw);
      if (restored != null && state != restored) state = restored;
    } catch (_) {
      // 读取失败就保持「跟随系统」。
    }
  }

  Future<void> setMode(ThemeMode mode) async {
    state = mode;
    try {
      await ref.read(keyValueStoreProvider).write(_key, mode.name);
    } catch (_) {
      // 写盘失败只影响下次启动，当前会话仍然生效。
    }
  }

  ThemeMode? _decode(String? raw) {
    return switch (raw) {
      'dark' => ThemeMode.dark,
      'light' => ThemeMode.light,
      'system' => ThemeMode.system,
      _ => null,
    };
  }
}

final appThemeModeProvider = NotifierProvider<AppThemeModeNotifier, ThemeMode>(
  AppThemeModeNotifier.new,
);
