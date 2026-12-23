import 'film.dart';

/// 本地收藏的一条记录。
///
/// 收藏保存的是列表/详情页拿到的 [Film] 元信息快照，不依赖网络；
/// 打开详情或播放时才会重新向站点取数。
class FavoriteFilm {
  const FavoriteFilm({required this.film, required this.savedAt});

  final Film film;
  final DateTime savedAt;

  String get id => film.id;
}
