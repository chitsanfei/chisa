import 'dart:convert';

import '../../domain/entities/watch_stats.dart';
import '../local/key_value_store.dart';

const String watchStatsStorageKey = 'chisa.watchStats.v1';

/// 用 key-value 存储一块 JSON 实现本地观看统计。
///
/// 读取失败、空数据或坏数据都按空统计处理；写入失败由调用方静默忽略。
class LocalWatchStatsRepository {
  LocalWatchStatsRepository({required this.store});

  final KeyValueStore store;

  Future<WatchStatsData> load() async {
    try {
      final raw = await store.read(watchStatsStorageKey);
      if (raw == null || raw.isEmpty) return WatchStatsData.empty;
      final decoded = jsonDecode(raw);
      return WatchStatsData.fromJson(decoded) ?? WatchStatsData.empty;
    } catch (_) {
      return WatchStatsData.empty;
    }
  }

  Future<void> save(WatchStatsData data) {
    return store.write(watchStatsStorageKey, jsonEncode(data.toJson()));
  }
}
