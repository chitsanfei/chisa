import 'film.dart';
import 'stream_source.dart';

/// watch 页解析出的完整影片信息。
class FilmDetail {
  const FilmDetail({
    required this.film,
    this.sources = const [],
    this.description,
    this.uploaderAvatarUrl,
    this.releasedAtLabel,
    this.ratingCount,
    this.commentCount = 0,
    this.related = const [],
  });

  final Film film;
  final List<StreamSource> sources;
  final String? description;
  final String? uploaderAvatarUrl;
  final String? releasedAtLabel;
  final int? ratingCount;
  final int commentCount;
  final List<Film> related;

  /// 所有直链里最早过期的时刻；null 表示站点没给签名。
  DateTime? get sourcesExpireAt {
    DateTime? earliest;
    for (final source in sources) {
      final expiry = source.expiresAt;
      if (expiry == null) continue;
      if (earliest == null || expiry.isBefore(earliest)) earliest = expiry;
    }
    return earliest;
  }

  bool hasExpiredSources({
    DateTime? at,
    Duration margin = const Duration(seconds: 60),
  }) {
    if (sources.isEmpty) return false;
    final now = at ?? DateTime.now().toUtc();
    return sources.every((source) => source.isExpired(at: now, margin: margin));
  }

  /// 播放时优先使用未过期的直链。
  List<StreamSource> playableSources({
    DateTime? at,
    Duration margin = const Duration(seconds: 60),
  }) {
    final now = at ?? DateTime.now().toUtc();
    return sources
        .where((source) => !source.isExpired(at: now, margin: margin))
        .toList(growable: false);
  }
}
