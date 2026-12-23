import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/film.dart';
import '../../domain/entities/watch_history_entry.dart';
import '../../domain/repositories/history_repository.dart';
import '../repositories/local_history_repository.dart';
import 'storage_providers.dart';

final historyRepositoryProvider = Provider<HistoryRepository>((ref) {
  return LocalHistoryRepository(store: ref.watch(keyValueStoreProvider));
});

/// 观看历史。历史不是关键路径：读取失败按空列表处理，写入失败静默忽略。
class HistoryNotifier extends AsyncNotifier<List<WatchHistoryEntry>> {
  Future<void> _tail = Future<void>.value();

  @override
  Future<List<WatchHistoryEntry>> build() async {
    final repository = ref.watch(historyRepositoryProvider);
    try {
      return await repository.load();
    } catch (_) {
      return const [];
    }
  }

  /// 记录播放进度；过短（< 2 秒）的打开不进入历史。
  Future<void> record({
    required Film film,
    required Duration position,
    required Duration duration,
  }) {
    if (duration <= Duration.zero || position < const Duration(seconds: 2)) {
      return Future<void>.value();
    }
    return _enqueue(() async {
      final repository = ref.read(historyRepositoryProvider);
      final entry = WatchHistoryEntry(
        film: film,
        position: position,
        duration: duration,
        updatedAt: DateTime.now(),
      );
      final next = await repository.upsert(entry);
      state = AsyncData(next);
    });
  }

  Future<void> remove(String filmId) {
    return _enqueue(() async {
      final next = await ref.read(historyRepositoryProvider).remove(filmId);
      state = AsyncData(next);
    });
  }

  Future<void> clear() {
    return _enqueue(() async {
      await ref.read(historyRepositoryProvider).clear();
      state = const AsyncData([]);
    });
  }

  Future<T> _enqueue<T>(Future<T> Function() action) {
    final result = _tail.then((_) => action());
    _tail = result.then<void>((_) {}, onError: (_) {});
    return result;
  }
}

final historyProvider =
    AsyncNotifierProvider<HistoryNotifier, List<WatchHistoryEntry>>(
      HistoryNotifier.new,
    );

/// 某部影片的续播位置；已看完或没有记录时为空。
final resumePositionProvider = Provider.family<Duration?, String>((ref, id) {
  final history = ref.watch(historyProvider).value;
  if (history == null) return null;
  for (final entry in history) {
    if (entry.id != id) continue;
    return entry.isFinished ? null : entry.position;
  }
  return null;
});
