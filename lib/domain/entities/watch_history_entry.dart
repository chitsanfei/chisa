import 'film.dart';

/// 一条本地观看记录。
///
/// 与收藏一样保存 Film 元信息快照，离线也能展示列表与进度；
/// 继续播放时再向站点重新取详情和直链。
class WatchHistoryEntry {
  const WatchHistoryEntry({
    required this.film,
    required this.position,
    required this.duration,
    required this.updatedAt,
  });

  final Film film;
  final Duration position;
  final Duration duration;
  final DateTime updatedAt;

  String get id => film.id;

  /// 0..1；时长未知时为 0。
  double get progress {
    final total = duration.inMilliseconds;
    if (total <= 0) return 0;
    return (position.inMilliseconds / total).clamp(0.0, 1.0);
  }

  bool get isFinished => duration > Duration.zero && progress >= 0.95;

  Duration get remaining {
    final left = duration - position;
    return left < Duration.zero ? Duration.zero : left;
  }
}
