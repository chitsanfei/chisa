import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/local/key_value_store.dart';
import '../../data/providers/storage_providers.dart';
import '../../domain/entities/film.dart';
import '../../domain/entities/watch_history_entry.dart';
import 'home_widget_snapshot.dart';

/// 把小组件快照推送到原生侧（Android 写入 AppWidget 数据并刷新桌面）。
abstract interface class HomeWidgetBridge {
  Future<void> update(HomeWidgetSnapshot snapshot);
}

class MethodChannelHomeWidgetBridge implements HomeWidgetBridge {
  const MethodChannelHomeWidgetBridge({
    this.channel = const MethodChannel('world.shizuku.chisa/widget'),
  });

  final MethodChannel channel;

  @override
  Future<void> update(HomeWidgetSnapshot snapshot) async {
    try {
      await channel.invokeMethod<void>('updateSnapshot', {
        'snapshot': jsonEncode(snapshot.toJson()),
      });
    } catch (_) {
      // iOS / 桌面 / 测试环境没有对应原生实现时静默忽略。
    }
  }
}

final homeWidgetBridgeProvider = Provider<HomeWidgetBridge>((ref) {
  return const MethodChannelHomeWidgetBridge();
});

/// 维护桌面小组件数据：合并继续观看与最近更新，持久化并推送给原生。
///
/// 所有 sync 串行执行，避免历史与首页结果互相覆盖；内容未变化时不重复推送。
class HomeWidgetService {
  HomeWidgetService({
    required this.store,
    required this.bridge,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  static const storageKey = 'chisa.homeWidget.v1';
  static const maxContinue = 2;
  static const maxRecent = 3;

  final KeyValueStore store;
  final HomeWidgetBridge bridge;
  final DateTime Function() _clock;

  HomeWidgetSnapshot? _last;
  Future<void> _tail = Future<void>.value();

  Future<void> sync({
    List<WatchHistoryEntry>? history,
    List<Film>? recentFilms,
  }) {
    if (history == null && recentFilms == null) {
      return Future<void>.value();
    }
    final result = _tail.then(
      (_) => _sync(history: history, recentFilms: recentFilms),
    );
    _tail = result.then<void>((_) {}, onError: (_) {});
    return result;
  }

  Future<void> _sync({
    List<WatchHistoryEntry>? history,
    List<Film>? recentFilms,
  }) async {
    final previous = _last ?? await _readCached();
    final continueItems = history != null
        ? buildHomeWidgetSnapshot(
            history: history,
            recentUpdates: const [],
          ).continueWatching
        : previous?.continueWatching ?? const <HomeWidgetContinueItem>[];
    final recentItems = recentFilms != null
        ? recentItemsFromFilms(recentFilms, limit: maxRecent)
        : previous?.recentUpdates ?? const <HomeWidgetRecentItem>[];

    final normalizedContinue = continueItems
        .take(maxContinue)
        .toList(growable: false);
    final normalizedRecent = recentItems
        .take(maxRecent)
        .toList(growable: false);

    if (previous != null &&
        _sameContinue(previous.continueWatching, normalizedContinue) &&
        _sameRecent(previous.recentUpdates, normalizedRecent)) {
      _last = previous;
      return;
    }

    final next = HomeWidgetSnapshot(
      continueWatching: normalizedContinue,
      recentUpdates: normalizedRecent,
      generatedAtMs: _clock().millisecondsSinceEpoch,
    );
    _last = next;
    try {
      await store.write(storageKey, jsonEncode(next.toJson()));
    } catch (_) {
      // 本地缓存失败不影响推送。
    }
    try {
      await bridge.update(next);
    } catch (_) {
      // 原生侧不可用时静默忽略。
    }
  }

  Future<HomeWidgetSnapshot?> _readCached() async {
    try {
      return HomeWidgetSnapshot.fromJsonString(await store.read(storageKey));
    } catch (_) {
      return null;
    }
  }

  bool _sameContinue(
    List<HomeWidgetContinueItem> a,
    List<HomeWidgetContinueItem> b,
  ) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      final left = a[i];
      final right = b[i];
      if (left.id != right.id ||
          left.title != right.title ||
          left.progress != right.progress ||
          left.positionSeconds != right.positionSeconds) {
        return false;
      }
    }
    return true;
  }

  bool _sameRecent(List<HomeWidgetRecentItem> a, List<HomeWidgetRecentItem> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].id != b[i].id || a[i].title != b[i].title) return false;
    }
    return true;
  }
}

final homeWidgetServiceProvider = Provider<HomeWidgetService>((ref) {
  return HomeWidgetService(
    store: ref.watch(keyValueStoreProvider),
    bridge: ref.watch(homeWidgetBridgeProvider),
  );
});
