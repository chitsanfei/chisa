import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers/storage_providers.dart';

/// 用户订阅的标签，用于首页 / 搜索页出现新片时发本地通知。
const String tagSubscriptionsStorageKey = 'chisa.tagSubscriptions.v1';

/// 解析订阅表；坏数据或读取失败一律按空集合处理。
Set<String> decodeTagSubscriptions(String? raw) {
  if (raw == null || raw.isEmpty) return <String>{};
  try {
    final decoded = jsonDecode(raw);
    final values = switch (decoded) {
      List<Object?> list => list,
      Map<Object?, Object?> map when map['tags'] is List =>
        (map['tags']! as List).cast<Object?>(),
      _ => const <Object?>[],
    };
    return {
      for (final value in values)
        if (value is String && value.trim().isNotEmpty) value.trim(),
    };
  } catch (_) {
    return <String>{};
  }
}

class TagSubscriptionsNotifier extends AsyncNotifier<Set<String>> {
  @override
  Future<Set<String>> build() async {
    try {
      final raw = await ref
          .read(keyValueStoreProvider)
          .read(tagSubscriptionsStorageKey);
      return decodeTagSubscriptions(raw);
    } catch (_) {
      return <String>{};
    }
  }

  Future<void> toggle(String tag) async {
    final normalized = tag.trim();
    if (normalized.isEmpty) return;
    final current = await future;
    final next = {...current};
    if (!next.remove(normalized)) next.add(normalized);
    await _set(next);
  }

  Future<void> subscribe(String tag) async {
    final normalized = tag.trim();
    if (normalized.isEmpty) return;
    final current = await future;
    if (current.contains(normalized)) return;
    await _set({...current, normalized});
  }

  Future<void> unsubscribe(String tag) async {
    final normalized = tag.trim();
    if (normalized.isEmpty) return;
    final current = await future;
    if (!current.contains(normalized)) return;
    await _set({...current}..remove(normalized));
  }

  Future<void> clear() => _set(<String>{});

  Future<void> _set(Set<String> next) async {
    state = AsyncData(next);
    try {
      final sorted = next.toList()..sort();
      await ref
          .read(keyValueStoreProvider)
          .write(tagSubscriptionsStorageKey, jsonEncode(sorted));
    } catch (_) {
      // 写盘失败只影响下次启动；当前会话仍按内存里的订阅生效。
    }
  }
}

final tagSubscriptionsProvider =
    AsyncNotifierProvider<TagSubscriptionsNotifier, Set<String>>(
      TagSubscriptionsNotifier.new,
    );
