/// 一档 MP4 直链。
///
/// 站点的 `secure=<base64>,<epoch>` 是服务端签发的过期时间，
/// 客户端不计算签名，只在过期前使用、过期后重新抓详情页。
class StreamSource {
  const StreamSource({
    required this.url,
    required this.quality,
    this.expiresAt,
    this.localPath,
  });

  factory StreamSource.fromUrl(String url, {int? quality}) {
    return StreamSource(
      url: url,
      quality: quality ?? _qualityFromUrl(url) ?? 0,
      expiresAt: signedUrlExpiry(url),
    );
  }

  final String url;

  /// 纵向分辨率，例如 720。
  final int quality;

  final DateTime? expiresAt;

  /// 已离线下载到本机的文件路径；存在时播放页优先用它。
  final String? localPath;

  bool get isLocal => localPath != null && localPath!.isNotEmpty;

  String get label => quality > 0 ? '${quality}p' : 'MP4';

  StreamSource asLocal(String path) {
    return StreamSource(
      url: url,
      quality: quality,
      expiresAt: expiresAt,
      localPath: path,
    );
  }

  bool isExpired({
    DateTime? at,
    Duration margin = const Duration(seconds: 60),
  }) {
    final expiry = expiresAt;
    if (expiry == null) return false;
    final now = at ?? DateTime.now().toUtc();
    return !now.add(margin).isBefore(expiry);
  }

  static int? _qualityFromUrl(String url) {
    final match = RegExp(r'-(\d{3,4})p\.mp4').firstMatch(url);
    return match == null ? null : int.tryParse(match.group(1)!);
  }
}

/// 解析 `secure=...,<epoch>` 形式的签名过期时间。
DateTime? signedUrlExpiry(String url) {
  final secure = Uri.tryParse(url)?.queryParameters['secure'];
  if (secure == null) return null;

  final comma = secure.lastIndexOf(',');
  if (comma < 0 || comma == secure.length - 1) return null;

  final epoch = int.tryParse(secure.substring(comma + 1));
  if (epoch == null || epoch <= 0) return null;

  return DateTime.fromMillisecondsSinceEpoch(epoch * 1000, isUtc: true);
}
