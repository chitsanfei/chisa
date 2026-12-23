import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers/storage_providers.dart';

const String ageGateStorageKey = 'chisa.ageConfirmed.v1';

/// 首次启动的 18+ 确认状态。
///
/// null 表示正在读取本地标记；true/false 分别表示已确认/未确认。
class AgeGateNotifier extends Notifier<bool?> {
  @override
  bool? build() {
    _restore();
    return null;
  }

  Future<void> _restore() async {
    try {
      final raw = await ref.read(keyValueStoreProvider).read(ageGateStorageKey);
      final restored = raw == 'true';
      if (state != restored) state = restored;
    } catch (_) {
      // 读取失败时按未确认处理，最多再确认一次。
      if (state != false) state = false;
    }
  }

  Future<void> confirm() async {
    state = true;
    try {
      await ref.read(keyValueStoreProvider).write(ageGateStorageKey, 'true');
    } catch (_) {
      // 写盘失败只影响下次启动。
    }
  }
}

final ageGateProvider = NotifierProvider<AgeGateNotifier, bool?>(
  AgeGateNotifier.new,
);
