import '../entities/favorite_film.dart';
import '../entities/film.dart';

/// 本地收藏存储。实现可以是 shared_preferences、文件或数据库。
abstract interface class FavoriteRepository {
  /// 全部收藏，最近收藏的排在最前。
  Future<List<FavoriteFilm>> load();

  /// 新增或更新（以影片 id 去重），返回更新后的完整列表。
  Future<List<FavoriteFilm>> upsert(Film film);

  /// 取消收藏；不存在时视为成功。返回更新后的完整列表。
  Future<List<FavoriteFilm>> remove(String filmId);
}
