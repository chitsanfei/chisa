import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/providers/storage_providers.dart';

/// 最近搜索关键词：去重、按最近使用排序，最多保留 10 条。
class SearchHistoryNotifier extends Notifier<List<String>> {
  static const storageKey = 'chisa.searchHistory.v1';
  static const maxEntries = 10;

  @override
  List<String> build() {
    _restore();
    return const [];
  }

  Future<void> _restore() async {
    try {
      final raw = await ref.read(keyValueStoreProvider).read(storageKey);
      if (raw == null || raw.isEmpty) return;
      state = parseSearchHistory(raw);
    } catch (_) {
      // 坏数据或读取失败按空历史处理。
    }
  }

  /// 记录一次搜索。空串会被忽略；重复项移到最前面。
  void record(String keyword) {
    final value = keyword.trim();
    if (value.isEmpty) return;

    final next = <String>[
      value,
      ...state.where((entry) => entry.toLowerCase() != value.toLowerCase()),
    ].take(maxEntries).toList(growable: false);

    if (_sameAs(state, next)) return;
    state = next;
    _persist();
  }

  void clear() {
    if (state.isEmpty) return;
    state = const [];
    _persist();
  }

  /// 删除单条历史（忽略大小写与首尾空白）；不存在时不做任何事。
  void remove(String keyword) {
    final value = keyword.trim().toLowerCase();
    if (value.isEmpty) return;
    final next = [
      for (final entry in state)
        if (entry.toLowerCase() != value) entry,
    ];
    if (next.length == state.length) return;
    state = List.unmodifiable(next);
    _persist();
  }

  void _persist() {
    try {
      ref
          .read(keyValueStoreProvider)
          .write(storageKey, jsonEncode(state))
          .catchError((_) {});
    } catch (_) {
      // 写盘失败只影响下次启动。
    }
  }

  static List<String> parseSearchHistory(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      final seen = <String>{};
      final result = <String>[];
      for (final value in decoded) {
        if (value is! String) continue;
        final keyword = value.trim();
        if (keyword.isEmpty) continue;
        if (!seen.add(keyword.toLowerCase())) continue;
        result.add(keyword);
        if (result.length == maxEntries) break;
      }
      return List.unmodifiable(result);
    } catch (_) {
      return const [];
    }
  }

  bool _sameAs(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

final searchHistoryProvider =
    NotifierProvider<SearchHistoryNotifier, List<String>>(
      SearchHistoryNotifier.new,
    );
