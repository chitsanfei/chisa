import 'dart:async';
import 'dart:convert';

import '../../domain/entities/watch_history_entry.dart';
import '../../domain/repositories/history_repository.dart';
import '../local/film_json.dart';
import '../local/key_value_store.dart';

const String historyStorageKey = 'chisa.history.v2';
const String legacyHistoryStorageKey = 'chisa.history.v1';

/// 数据结构版本：
/// - v1：`updatedAt` 存 ISO 字符串；
/// - v2：`updatedAtMs` 存毫秒时间戳（读取侧仍兼容 v1）。
const int historySchemaVersion = 2;

/// 最多保留的观看记录条数，超出时丢弃最旧的。
const int maxHistoryEntries = 200;

/// 用 key-value 存储一块 JSON 实现观看历史。
///
/// 与收藏相同：读改写串行化，坏数据按空历史处理。
class LocalHistoryRepository implements HistoryRepository {
  LocalHistoryRepository({
    required this.store,
    DateTime Function()? clock,
    this.limit = maxHistoryEntries,
  }) : _clock = clock ?? DateTime.now;

  final KeyValueStore store;
  final DateTime Function() _clock;
  final int limit;
  Future<void> _tail = Future<void>.value();

  @override
  Future<List<WatchHistoryEntry>> load() => _serialized(_read);

  @override
  Future<List<WatchHistoryEntry>> upsert(WatchHistoryEntry entry) {
    return _serialized(() async {
      final items = await _read();
      final next = <WatchHistoryEntry>[
        WatchHistoryEntry(
          film: entry.film,
          position: entry.position,
          duration: entry.duration,
          updatedAt: _clock(),
        ),
        for (final item in items)
          if (item.id != entry.id) item,
      ];
      final trimmed = next.length > limit ? next.sublist(0, limit) : next;
      await _write(trimmed);
      return trimmed;
    });
  }

  @override
  Future<List<WatchHistoryEntry>> remove(String filmId) =>
      _serialized(() async {
        final items = await _read();
        final next = [
          for (final item in items)
            if (item.id != filmId) item,
        ];
        if (next.length != items.length) {
          await _write(next);
        }
        return next;
      });

  @override
  Future<void> clear() => _serialized(
    () => store.write(
      historyStorageKey,
      jsonEncode({'version': historySchemaVersion, 'items': const []}),
    ),
  );

  Future<T> _serialized<T>(Future<T> Function() action) {
    final result = _tail.then((_) => action());
    _tail = result.then<void>((_) {}, onError: (_) {});
    return result;
  }

  Future<List<WatchHistoryEntry>> _read() async {
    final raw = await store.read(historyStorageKey);
    if (raw != null) {
      final current = _decode(raw);
      if (current != null) return current;
    }

    // v1 → v2：读到旧 key 时顺便迁移，写成功后下次直接读 v2。
    final legacyRaw = await store.read(legacyHistoryStorageKey);
    if (legacyRaw == null) return const [];

    final migrated = _decode(legacyRaw);
    if (migrated == null) return const [];
    await _write(migrated);
    return migrated;
  }

  /// 返回 null 表示数据不可读或版本比当前更新，调用方按空历史处理。
  List<WatchHistoryEntry>? _decode(String raw) {
    if (raw.isEmpty) return const [];

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      final items = decoded['items'];
      if (items is! List) return null;

      final version = (decoded['version'] as num?)?.toInt() ?? 1;
      if (version > historySchemaVersion) return null;

      final entries = <WatchHistoryEntry>[];
      final seen = <String>{};
      for (final item in items) {
        final entry = _entryFromJson(item);
        if (entry == null || !seen.add(entry.id)) continue;
        entries.add(entry);
      }
      return entries;
    } on FormatException {
      return null;
    }
  }

  Future<void> _write(List<WatchHistoryEntry> items) {
    final payload = jsonEncode({
      'version': historySchemaVersion,
      'items': [for (final item in items) _entryToJson(item)],
    });
    return store.write(historyStorageKey, payload);
  }
}

Map<String, Object?> _entryToJson(WatchHistoryEntry entry) {
  return {
    'film': filmToJson(entry.film),
    'positionMs': entry.position.inMilliseconds,
    'durationMs': entry.duration.inMilliseconds,
    'updatedAtMs': entry.updatedAt.millisecondsSinceEpoch,
  };
}

WatchHistoryEntry? _entryFromJson(Object? value) {
  if (value is! Map) return null;
  final film = filmFromJson(value['film']);
  if (film == null) return null;

  final position = _asDuration(value['positionMs']);
  final duration = _asDuration(value['durationMs']);
  final updatedAtMs = value['updatedAtMs'];
  final legacyUpdatedAt = value['updatedAt'];

  final updatedAt = switch (updatedAtMs) {
    final num ms => DateTime.fromMillisecondsSinceEpoch(ms.toInt()),
    _ =>
      legacyUpdatedAt is String
          ? (DateTime.tryParse(legacyUpdatedAt)?.toLocal() ?? DateTime.now())
          : DateTime.now(),
  };

  return WatchHistoryEntry(
    film: film,
    position: position,
    duration: duration,
    updatedAt: updatedAt,
  );
}

Duration _asDuration(Object? value) {
  if (value is num) {
    final ms = value.toInt();
    return ms < 0 ? Duration.zero : Duration(milliseconds: ms);
  }
  return Duration.zero;
}
