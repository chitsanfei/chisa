/// 将 `chisa://watch/:id` / `chisa://watch/:id/play?t=秒` 深链映射为 go_router 路由路径。
///
/// 支持 `chisa://watch/A80` 与 `chisa:/watch/A80` 两种写法；
/// `.../play?t=120` 用于桌面小组件的「继续观看」直达续播。
/// 非本应用 scheme 或缺少影片 id 时返回 null。
String? locationForDeepLink(Uri uri) {
  if (uri.scheme != 'chisa') return null;
  final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
  String? id;
  String? sub;
  if (uri.host == 'watch' && segments.isNotEmpty) {
    id = segments.first;
    if (segments.length >= 2) sub = segments[1];
  } else if (uri.host.isEmpty &&
      segments.length >= 2 &&
      segments.first == 'watch') {
    id = segments[1];
    if (segments.length >= 3) sub = segments[2];
  }
  if (id == null || id.isEmpty) return null;
  if (sub == 'play') {
    final seconds = int.tryParse(uri.queryParameters['t'] ?? '');
    final query = seconds != null && seconds > 0 ? '?t=$seconds' : '';
    return '/watch/${Uri.encodeComponent(id)}/play$query';
  }
  return '/watch/${Uri.encodeComponent(id)}';
}

/// `chisa://watch/:id` 分享链接。
String shareLinkForFilm(String id) =>
    'chisa://watch/${Uri.encodeComponent(id)}';
