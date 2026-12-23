/// 一部影片（对应站点 watch 页）。
///
/// 纯 Dart，不依赖 Flutter。列表卡片缺少的字段（简介、标签等）可以为空，
/// 详情页会把同一部影片补全成 [FilmDetail]。
class Film {
  const Film({
    required this.id,
    required this.title,
    required this.tags,
    required this.durationMinutes,
    required this.artworkSeed,
    this.tagline,
    this.progress,
    this.progressLabel,
    this.coverUrl,
    this.durationLabel,
    this.ratingPercent,
    this.viewsLabel,
    this.uploader,
    this.uploadedAtLabel,
  });

  final String id;
  final String title;
  final String? tagline;
  final List<String> tags;
  final int durationMinutes;

  /// 没有封面图之前，用种子生成确定性的渐变海报。
  final int artworkSeed;

  /// 0..1；null 表示未开始观看。
  final double? progress;

  /// 例如 EP.03。
  final String? progressLabel;

  /// 站点封面；带签名参数，展示层应按去掉 `secure` 的地址做图片缓存 key。
  final String? coverUrl;

  /// 原始时长文本，例如 `25:15`；比 [durationMinutes] 更精确。
  final String? durationLabel;

  /// 好评比例 0..100。
  final int? ratingPercent;

  /// 原始观看数文本，例如 `4.3萬次`。
  final String? viewsLabel;

  final String? uploader;

  /// 原始上传时间文本，例如 `6小時前`。
  final String? uploadedAtLabel;

  /// 列表角标用的时长文案；未知时返回空串，避免显示「0m」。
  String get displayDuration {
    final label = durationLabel;
    if (label != null && label.isNotEmpty) return label;
    return durationMinutes > 0 ? '${durationMinutes}m' : '';
  }

  bool get hasProgress => progress != null;

  /// 复制一份并替换观看进度；首页「继续观看」用历史里的实时进度覆盖快照。
  Film withProgress(double? progress) {
    return Film(
      id: id,
      title: title,
      tags: tags,
      durationMinutes: durationMinutes,
      artworkSeed: artworkSeed,
      tagline: tagline,
      progress: progress,
      progressLabel: progressLabel,
      coverUrl: coverUrl,
      durationLabel: durationLabel,
      ratingPercent: ratingPercent,
      viewsLabel: viewsLabel,
      uploader: uploader,
      uploadedAtLabel: uploadedAtLabel,
    );
  }
}
