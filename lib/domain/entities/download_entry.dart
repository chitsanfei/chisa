import 'film.dart';

/// 离线下载的生命周期状态。
enum DownloadStatus { queued, downloading, paused, completed, failed }

/// 一部影片某个清晰度的离线下载。
///
/// 只持久化影片快照、清晰度与字节进度；直链本身带签名且会过期，
/// 续传时由仓库重新抓详情页获取新直链。
class DownloadEntry {
  const DownloadEntry({
    required this.film,
    required this.quality,
    required this.status,
    this.bytesReceived = 0,
    this.totalBytes = 0,
    this.error,
    this.createdAt,
    this.retryCount = 0,
  });

  final Film film;
  final int quality;
  final DownloadStatus status;
  final int bytesReceived;
  final int totalBytes;
  final String? error;
  final DateTime? createdAt;

  /// 自动重试已用次数；手动重试会清零。
  final int retryCount;

  String get id => film.id;

  String get fileName {
    final safeId = film.id.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    return '${safeId}_${quality > 0 ? '${quality}p' : 'mp4'}.mp4';
  }

  bool get isCompleted => status == DownloadStatus.completed;

  bool get isActive =>
      status == DownloadStatus.downloading || status == DownloadStatus.queued;

  double get progress {
    final total = totalBytes;
    if (total <= 0) return 0;
    return (bytesReceived / total).clamp(0.0, 1.0);
  }

  DownloadEntry copyWith({
    DownloadStatus? status,
    int? bytesReceived,
    int? totalBytes,
    String? error,
    bool clearError = false,
    int? retryCount,
  }) {
    return DownloadEntry(
      film: film,
      quality: quality,
      status: status ?? this.status,
      bytesReceived: bytesReceived ?? this.bytesReceived,
      totalBytes: totalBytes ?? this.totalBytes,
      error: error ?? (clearError ? null : this.error),
      createdAt: createdAt,
      retryCount: retryCount ?? this.retryCount,
    );
  }

  Map<String, Object?> toJson() {
    return {
      'film': {
        'id': film.id,
        'title': film.title,
        'tags': film.tags,
        'durationMinutes': film.durationMinutes,
        'artworkSeed': film.artworkSeed,
        if (film.coverUrl != null) 'coverUrl': film.coverUrl,
        if (film.durationLabel != null) 'durationLabel': film.durationLabel,
        if (film.uploader != null) 'uploader': film.uploader,
        if (film.uploadedAtLabel != null)
          'uploadedAtLabel': film.uploadedAtLabel,
        if (film.ratingPercent != null) 'ratingPercent': film.ratingPercent,
        if (film.viewsLabel != null) 'viewsLabel': film.viewsLabel,
      },
      'quality': quality,
      'status': status.name,
      'bytesReceived': bytesReceived,
      'totalBytes': totalBytes,
      if (error != null) 'error': error,
      if (createdAt != null) 'createdAt': createdAt!.millisecondsSinceEpoch,
      if (retryCount > 0) 'retryCount': retryCount,
    };
  }

  static DownloadEntry? fromJson(Object? value) {
    if (value is! Map) return null;
    final filmJson = value['film'];
    if (filmJson is! Map) return null;

    final id = filmJson['id'];
    final title = filmJson['title'];
    if (id is! String || id.isEmpty || title is! String) return null;

    final tags = filmJson['tags'];
    final quality = _asInt(value['quality']) ?? 0;
    final status = DownloadStatus.values.firstWhere(
      (item) => item.name == value['status'],
      orElse: () => DownloadStatus.paused,
    );
    final createdAt = _asInt(value['createdAt']);

    return DownloadEntry(
      film: Film(
        id: id,
        title: title,
        tags: tags is List
            ? [
                for (final tag in tags)
                  if (tag is String) tag,
              ]
            : const [],
        durationMinutes: _asInt(filmJson['durationMinutes']) ?? 0,
        artworkSeed: _asInt(filmJson['artworkSeed']) ?? _seedFrom(id),
        coverUrl: _asString(filmJson['coverUrl']),
        durationLabel: _asString(filmJson['durationLabel']),
        uploader: _asString(filmJson['uploader']),
        uploadedAtLabel: _asString(filmJson['uploadedAtLabel']),
        ratingPercent: _asInt(filmJson['ratingPercent']),
        viewsLabel: _asString(filmJson['viewsLabel']),
      ),
      quality: quality,
      status: status,
      bytesReceived: _asInt(value['bytesReceived']) ?? 0,
      totalBytes: _asInt(value['totalBytes']) ?? 0,
      error: _asString(value['error']),
      createdAt: createdAt == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(createdAt),
      retryCount: (_asInt(value['retryCount']) ?? 0).clamp(0, 99),
    );
  }
}

int? _asInt(Object? value) => value is num ? value.toInt() : null;

String? _asString(Object? value) =>
    value is String && value.isNotEmpty ? value : null;

int _seedFrom(String id) {
  var hash = 17;
  for (final unit in id.codeUnits) {
    hash = (hash * 31 + unit) & 0x7fffffff;
  }
  return hash;
}
