import '../../domain/entities/film.dart';

/// Film 与 JSON 的互转。收藏与历史共用，字段增删只改这一处。
Map<String, Object?> filmToJson(Film film) {
  return {
    'id': film.id,
    'title': film.title,
    if (film.tagline != null) 'tagline': film.tagline,
    'tags': film.tags,
    'durationMinutes': film.durationMinutes,
    'artworkSeed': film.artworkSeed,
    if (film.progress != null) 'progress': film.progress,
    if (film.progressLabel != null) 'progressLabel': film.progressLabel,
    if (film.coverUrl != null) 'coverUrl': film.coverUrl,
    if (film.durationLabel != null) 'durationLabel': film.durationLabel,
    if (film.ratingPercent != null) 'ratingPercent': film.ratingPercent,
    if (film.viewsLabel != null) 'viewsLabel': film.viewsLabel,
    if (film.uploader != null) 'uploader': film.uploader,
    if (film.uploadedAtLabel != null) 'uploadedAtLabel': film.uploadedAtLabel,
  };
}

/// 宽松解析：缺 id / title 视为坏数据返回 null，其余字段尽量恢复。
Film? filmFromJson(Object? value) {
  if (value is! Map) return null;
  final id = value['id'];
  final title = value['title'];
  if (id is! String || id.isEmpty || title is! String) return null;

  final tags = value['tags'];
  final progress = _asDouble(value['progress']);
  final rating = _asInt(value['ratingPercent']);

  return Film(
    id: id,
    title: title,
    tags: tags is List
        ? [
            for (final tag in tags)
              if (tag is String) tag,
          ]
        : const [],
    durationMinutes: _asInt(value['durationMinutes']) ?? 0,
    artworkSeed: _asInt(value['artworkSeed']) ?? seedFrom(id),
    tagline: _asString(value['tagline']),
    progress: progress?.clamp(0.0, 1.0).toDouble(),
    progressLabel: _asString(value['progressLabel']),
    coverUrl: _asString(value['coverUrl']),
    durationLabel: _asString(value['durationLabel']),
    ratingPercent: rating?.clamp(0, 100).toInt(),
    viewsLabel: _asString(value['viewsLabel']),
    uploader: _asString(value['uploader']),
    uploadedAtLabel: _asString(value['uploadedAtLabel']),
  );
}

String? _asString(Object? value) {
  if (value is! String || value.isEmpty) return null;
  return value;
}

int? _asInt(Object? value) {
  if (value is num) return value.toInt();
  return null;
}

double? _asDouble(Object? value) {
  if (value is num) return value.toDouble();
  return null;
}

/// 缺少 artworkSeed 时用 id 生成一个跨进程稳定的种子。
int seedFrom(String id) {
  var hash = 17;
  for (final unit in id.codeUnits) {
    hash = (hash * 31 + unit) & 0x7fffffff;
  }
  return hash;
}
