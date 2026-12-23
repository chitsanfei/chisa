import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/watch_stats.dart';
import '../repositories/local_watch_stats_repository.dart';
import 'storage_providers.dart';

/// 当前时间来源，便于统计页与测试固定「本周」。
final watchStatsClockProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);

final watchStatsRepositoryProvider = Provider<LocalWatchStatsRepository>((
  ref,
) {
  return LocalWatchStatsRepository(store: ref.watch(keyValueStoreProvider));
});

/// 观看统计：播放器按秒累加，写入串行化并持久化到本机。
class WatchStatsNotifier extends AsyncNotifier<WatchStatsData> {
  Future<void> _tail = Future<void>.value();

  @override
  Future<WatchStatsData> build() async {
    try {
      return await ref.watch(watchStatsRepositoryProvider).load();
    } catch (_) {
      return WatchStatsData.empty;
    }
  }

  /// 记录一次观看秒数；非正数忽略，写入失败不影响内存状态。
  Future<void> record({
    required String category,
    required int seconds,
    DateTime? at,
  }) {
    if (seconds <= 0) return Future<void>.value();
    return _enqueue(() async {
      WatchStatsData base;
      try {
        base = await future;
      } catch (_) {
        base = WatchStatsData.empty;
      }
      final timestamp = at ?? ref.read(watchStatsClockProvider)();
      final next = base.add(
        category: category,
        seconds: seconds,
        at: timestamp,
      );
      state = AsyncData(next);
      try {
        await ref.read(watchStatsRepositoryProvider).save(next);
      } catch (_) {
        // 落盘失败只影响下次启动，本次会话统计仍然保留。
      }
    });
  }

  Future<T> _enqueue<T>(Future<T> Function() action) {
    final result = _tail.then((_) => action());
    _tail = result.then<void>((_) {}, onError: (_) {});
    return result;
  }
}

final watchStatsProvider =
    AsyncNotifierProvider<WatchStatsNotifier, WatchStatsData>(
      WatchStatsNotifier.new,
    );

/// 以当前自然周为范围的统计快照；数据尚未加载时为空快照。
final watchStatsSnapshotProvider = Provider<WatchStatsSnapshot>((ref) {
  final data = ref.watch(watchStatsProvider).value ?? WatchStatsData.empty;
  final now = ref.watch(watchStatsClockProvider)();
  return WatchStatsSnapshot.fromData(data, now: now);
});
