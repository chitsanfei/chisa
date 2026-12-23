import 'dart:async';
import 'dart:convert';

import '../../domain/entities/favorite_film.dart';
import '../../domain/entities/film.dart';
import '../../domain/repositories/favorite_repository.dart';
import '../local/film_json.dart';
import '../local/key_value_store.dart';

/// shared_preferences 中保存收藏的 key；换格式时请同时升级 version。
const String favoriteStorageKey = 'chisa.favorites.v1';

const int _schemaVersion = 1;

/// 用 key-value 存储一块 JSON 实现收藏。
///
/// 写入是「读列表 → 改 → 整体写回」，用 [_serialized] 串行化，避免快速连点
/// 时两个写操作相互覆盖。存储内容损坏时按空收藏处理，不阻挡 App 启动。
class LocalFavoriteRepository implements FavoriteRepository {
  LocalFavoriteRepository({required this.store, DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final KeyValueStore store;
  final DateTime Function() _clock;
  Future<void> _tail = Future<void>.value();

  @override
  Future<List<FavoriteFilm>> load() => _serialized(_read);

  @override
  Future<List<FavoriteFilm>> upsert(Film film) => _serialized(() async {
    final items = await _read();
    final next = <FavoriteFilm>[
      FavoriteFilm(film: film, savedAt: _clock()),
      for (final item in items)
        if (item.id != film.id) item,
    ];
    await _write(next);
    return next;
  });

  @override
  Future<List<FavoriteFilm>> remove(String filmId) => _serialized(() async {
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

  Future<T> _serialized<T>(Future<T> Function() action) {
    final result = _tail.then((_) => action());
    _tail = result.then<void>((_) {}, onError: (_) {});
    return result;
  }

  Future<List<FavoriteFilm>> _read() async {
    final raw = await store.read(favoriteStorageKey);
    if (raw == null || raw.isEmpty) return const [];

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return const [];
      final items = decoded['items'];
      if (items is! List) return const [];

      final favorites = <FavoriteFilm>[];
      final seen = <String>{};
      for (final item in items) {
        final favorite = _favoriteFromJson(item);
        // 坏条目跳过；重复 id 只保留最先出现（最近）的一条。
        if (favorite == null || !seen.add(favorite.id)) continue;
        favorites.add(favorite);
      }
      return favorites;
    } on FormatException {
      return const [];
    }
  }

  Future<void> _write(List<FavoriteFilm> items) {
    final payload = jsonEncode({
      'version': _schemaVersion,
      'items': [for (final item in items) _favoriteToJson(item)],
    });
    return store.write(favoriteStorageKey, payload);
  }
}

Map<String, Object?> _favoriteToJson(FavoriteFilm favorite) {
  return {
    'savedAt': favorite.savedAt.toUtc().toIso8601String(),
    'film': filmToJson(favorite.film),
  };
}

FavoriteFilm? _favoriteFromJson(Object? value) {
  if (value is! Map) return null;
  final film = filmFromJson(value['film']);
  if (film == null) return null;

  final savedAt = value['savedAt'];
  return FavoriteFilm(
    film: film,
    savedAt: savedAt is String
        ? (DateTime.tryParse(savedAt)?.toLocal() ?? DateTime.now())
        : DateTime.now(),
  );
}
