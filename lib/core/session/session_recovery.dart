import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/local/key_value_store.dart';
import '../../data/providers/storage_providers.dart';

/// 一次应用会话的标记。启动时写入，正常离开 / 退到后台时删除。
class SessionSnapshot {
  const SessionSnapshot({required this.startedAt, this.lastRoute});

  final DateTime startedAt;
  final String? lastRoute;

  Map<String, Object?> toJson() => {
    'version': 1,
    'startedAt': startedAt.millisecondsSinceEpoch,
    if (lastRoute != null && lastRoute!.isNotEmpty) 'lastRoute': lastRoute,
  };

  String encode() => jsonEncode(toJson());

  /// 坏数据或旧版本一律当作「没有残留会话」，不让恢复逻辑挡住启动。
  static SessionSnapshot? tryDecode(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      final startedAt = decoded['startedAt'];
      if (startedAt is! num) return null;
      final route = decoded['lastRoute'];
      return SessionSnapshot(
        startedAt: DateTime.fromMillisecondsSinceEpoch(startedAt.toInt()),
        lastRoute: route is String && route.startsWith('/') ? route : null,
      );
    } catch (_) {
      return null;
    }
  }
}

class SessionRecoveryState {
  const SessionRecoveryState({this.previous, required this.current});

  /// 上一次进程留下的标记；非空表示上次没有正常退出。
  final SessionSnapshot? previous;

  final SessionSnapshot current;

  bool get hasPrevious => previous != null;

  SessionRecoveryState copyWith({
    SessionSnapshot? previous,
    bool clearPrevious = false,
    SessionSnapshot? current,
  }) {
    return SessionRecoveryState(
      previous: clearPrevious ? null : (previous ?? this.previous),
      current: current ?? this.current,
    );
  }
}

/// 记录当前会话与最后停留的页面。
///
/// 进程被系统杀死时无法执行清理，所以下次启动读到残留标记就提示恢复；
/// 正常退到后台时清除，重新回到前台时再写一份新的标记。
class SessionRecoveryNotifier extends AsyncNotifier<SessionRecoveryState> {
  static const storageKey = 'chisa.session.v1';

  bool _active = false;
  String? _lastRoute;

  KeyValueStore get _store => ref.read(keyValueStoreProvider);

  @override
  Future<SessionRecoveryState> build() async {
    SessionSnapshot? previous;
    try {
      previous = SessionSnapshot.tryDecode(await _store.read(storageKey));
    } catch (_) {
      // 读取失败时不提示，避免坏存储把启动拦住。
    }

    final current = SessionSnapshot(startedAt: DateTime.now());
    _active = true;
    _lastRoute = null;
    await _write(current);
    return SessionRecoveryState(previous: previous, current: current);
  }

  /// 路由变化时调用；只在真正换页时落盘。
  Future<void> recordRoute(String route) async {
    await future;
    if (!_active) return;
    final normalized = route.isEmpty ? '/' : route;
    if (_lastRoute == normalized) return;
    final value = state.value;
    if (value == null) return;

    _lastRoute = normalized;
    final current = SessionSnapshot(
      startedAt: value.current.startedAt,
      lastRoute: normalized,
    );
    state = AsyncData(value.copyWith(current: current));
    await _write(current);
  }

  /// 正常退到后台或退出时调用，下次不再提示。
  Future<void> markCleanExit() async {
    await future;
    _active = false;
    _lastRoute = null;
    try {
      await _store.remove(storageKey);
    } catch (_) {
      // 清理失败只可能多提示一次，不影响数据。
    }
  }

  /// 从后台回到前台：重新开始一次会话标记。
  Future<void> markStarted() async {
    await future;
    if (_active) return;
    _active = true;
    _lastRoute = null;
    final current = SessionSnapshot(startedAt: DateTime.now());
    state = AsyncData(
      state.value?.copyWith(current: current) ??
          SessionRecoveryState(current: current),
    );
    await _write(current);
  }

  /// 用户已经看过提示：保留当前会话标记，只收起恢复卡片。
  Future<void> dismissRecovery() async {
    await future;
    final value = state.value;
    if (value == null || !value.hasPrevious) return;
    state = AsyncData(value.copyWith(clearPrevious: true));
  }

  Future<void> _write(SessionSnapshot snapshot) async {
    try {
      await _store.write(storageKey, snapshot.encode());
    } catch (_) {
      // 会话标记是尽力而为：写失败最多少一次恢复提示。
    }
  }
}

final sessionRecoveryProvider =
    AsyncNotifierProvider<SessionRecoveryNotifier, SessionRecoveryState>(
      SessionRecoveryNotifier.new,
    );
