import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/film.dart';
import '../../data/local/key_value_store.dart';
import '../../data/providers/storage_providers.dart';
import '../settings/tag_subscriptions.dart';
import 'notification_service.dart';

/// 已经见过的影片 ID，避免同一条新片重复通知。
const String seenFilmsStorageKey = 'chisa.seenFilms.v1';
const int _maxSeenFilms = 1200;

/// 检查首页 / 搜索结果：第一次见到的影片若命中订阅标签，就发一条本地通知。
///
/// - 见过的所有影片都会记入 [seenFilmsStorageKey]，所以订阅前已经存在的影片
///   不会在订阅后补发通知；
/// - 通知前先落盘已见集合，进程中断也不会重复通知；
/// - 已退订的标签不再匹配，也不会补发。
class TagAlertService {
  TagAlertService({
    required this.store,
    required this.notifications,
    required this.subscriptions,
  });

  final KeyValueStore store;
  final NotificationService notifications;
  final Future<Set<String>> Function() subscriptions;
  Future<void> _tail = Future<void>.value();

  /// 返回本次新命中的影片列表（用于测试与调试）。
  ///
  /// 多次扫描串行执行，首页与搜索同时触发也不会把同一部新片通知两次。
  Future<List<Film>> scan(Iterable<Film> films) {
    final snapshot = films.toList();
    final result = _tail.then((_) => _scan(snapshot));
    _tail = result.then<void>((_) {}, onError: (_) {});
    return result;
  }

  Future<List<Film>> _scan(List<Film> films) async {
    final Set<String> subscribed;
    try {
      subscribed = await subscriptions();
    } catch (_) {
      return const [];
    }

    final seenList = await _readSeen();
    final seen = seenList.toSet();
    final freshIds = <String>[];
    final matched = <(Film, String)>[];
    final currentIds = <String>{};

    for (final film in films) {
      if (!currentIds.add(film.id)) continue;
      if (seen.contains(film.id)) continue;
      freshIds.add(film.id);
      if (subscribed.isEmpty) continue;
      for (final tag in film.tags) {
        if (!subscribed.contains(tag)) continue;
        matched.add((film, tag));
        break;
      }
    }

    if (freshIds.isNotEmpty) {
      final merged = <String>[
        ...freshIds,
        ...seenList.where((id) => !freshIds.contains(id)),
      ];
      if (merged.length > _maxSeenFilms) {
        merged.removeRange(_maxSeenFilms, merged.length);
      }
      await _writeSeen(merged);
    }

    for (final (film, tag) in matched) {
      try {
        await notifications.showNewFilm(film, matchedTag: tag);
      } catch (_) {
        // 通知失败不影响后续影片。
      }
    }
    return [for (final (film, _) in matched) film];
  }

  Future<List<String>> _readSeen() async {
    try {
      final raw = await store.read(seenFilmsStorageKey);
      if (raw == null || raw.isEmpty) return <String>[];
      final decoded = jsonDecode(raw);
      if (decoded is! List) return <String>[];
      return <String>[
        for (final value in decoded)
          if (value is String && value.isNotEmpty) value,
      ];
    } catch (_) {
      return <String>[];
    }
  }

  Future<void> _writeSeen(List<String> ids) async {
    try {
      await store.write(seenFilmsStorageKey, jsonEncode(ids));
    } catch (_) {
      // 写盘失败最多导致下次重复提醒，不阻塞主流程。
    }
  }
}

final tagAlertServiceProvider = Provider<TagAlertService>((ref) {
  return TagAlertService(
    store: ref.watch(keyValueStoreProvider),
    notifications: ref.watch(notificationServiceProvider),
    subscriptions: () => ref.read(tagSubscriptionsProvider.future),
  );
});
