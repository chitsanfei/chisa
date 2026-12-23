import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/favorite_film.dart';
import '../../domain/entities/film.dart';
import '../../domain/repositories/favorite_repository.dart';
import '../repositories/local_favorite_repository.dart';
import 'storage_providers.dart';

/// UI 只依赖 [FavoriteRepository]；测试里换成内存实现即可。
final favoriteRepositoryProvider = Provider<FavoriteRepository>((ref) {
  return LocalFavoriteRepository(store: ref.watch(keyValueStoreProvider));
});

/// 全 App 共享的收藏列表。读取失败（存储损坏/插件不可用）按空列表处理，
/// 不影响浏览功能；写入失败会抛给调用方，由界面提示。
class FavoritesNotifier extends AsyncNotifier<List<FavoriteFilm>> {
  Future<void> _tail = Future<void>.value();

  @override
  Future<List<FavoriteFilm>> build() async {
    final repository = ref.watch(favoriteRepositoryProvider);
    try {
      return await repository.load();
    } catch (_) {
      return const [];
    }
  }

  /// 收藏/取消收藏，返回操作后是否处于收藏状态。
  Future<bool> toggle(Film film) {
    return _enqueue(() async {
      final repository = ref.read(favoriteRepositoryProvider);
      // 直接读存储而不是读本 provider，避免 provider 依赖自身；
      // [_enqueue] 已保证同一 Notifier 内的读改写串行。
      final current = await repository.load();
      final active = current.any((item) => item.id == film.id);

      final next = active
          ? await repository.remove(film.id)
          : await repository.upsert(film);
      state = AsyncData(next);
      return !active;
    });
  }

  Future<void> remove(String filmId) {
    return _enqueue(() async {
      final repository = ref.read(favoriteRepositoryProvider);
      final next = await repository.remove(filmId);
      state = AsyncData(next);
    });
  }

  /// 串行化写操作，快速连点时不会基于旧列表互相覆盖。
  Future<T> _enqueue<T>(Future<T> Function() action) {
    final result = _tail.then((_) => action());
    _tail = result.then<void>((_) {}, onError: (_) {});
    return result;
  }
}

final favoritesProvider =
    AsyncNotifierProvider<FavoritesNotifier, List<FavoriteFilm>>(
      FavoritesNotifier.new,
    );

/// 单个影片的收藏状态，卡片和详情页共用。
final isFavoriteProvider = Provider.family<bool, String>((ref, filmId) {
  final favorites = ref.watch(favoritesProvider).value;
  if (favorites == null) return false;
  return favorites.any((item) => item.id == filmId);
});
