import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers/storage_providers.dart';
import 'app_strings.dart';

/// 界面语言选择，持久化到本机。
const String appLanguageStorageKey = 'chisa.language.v1';

class AppLanguageNotifier extends Notifier<AppLanguage> {
  @override
  AppLanguage build() {
    _restore();
    return AppLanguage.zhHant;
  }

  Future<void> _restore() async {
    try {
      final raw = await ref
          .read(keyValueStoreProvider)
          .read(appLanguageStorageKey);
      final restored = AppLanguage.fromCode(raw);
      if (restored != null && restored != state) state = restored;
    } catch (_) {
      // 读取失败就保持默认语言。
    }
  }

  Future<void> setLanguage(AppLanguage language) async {
    state = language;
    try {
      await ref
          .read(keyValueStoreProvider)
          .write(appLanguageStorageKey, language.code);
    } catch (_) {
      // 写盘失败只影响下次启动，当前会话仍然生效。
    }
  }
}

final appLanguageProvider = NotifierProvider<AppLanguageNotifier, AppLanguage>(
  AppLanguageNotifier.new,
);
