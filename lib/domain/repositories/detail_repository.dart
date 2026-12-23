import '../entities/film_detail.dart';

abstract interface class DetailRepository {
  /// 获取详情。缓存里的直链即将过期时会自动重抓 watch 页；
  /// [refresh] 强制忽略缓存。
  Future<FilmDetail> fetchDetail(String videoId, {bool refresh = false});
}
