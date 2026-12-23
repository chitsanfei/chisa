/// 图片签名参数每次都变，缓存 key 去掉 `secure`，避免重复下载同一张图。
String stableImageCacheKey(String url) {
  final uri = Uri.tryParse(url);
  if (uri == null) return url;

  final params = Map<String, String>.of(uri.queryParameters)..remove('secure');
  if (params.isEmpty) {
    final text = uri.toString();
    final query = text.indexOf('?');
    return query == -1 ? text : text.substring(0, query);
  }
  return uri.replace(queryParameters: params).toString();
}

/// 解码宽度档位（物理像素）。
///
/// 不同设备 DPR 与布局微调会把同一张封面算成不同宽度；落到固定桶后，
/// 内存 / 磁盘缓存可以跨设备布局与页面复用，不会重复解码整张大图。
const List<int> imageWidthBuckets = [
  160,
  240,
  320,
  480,
  640,
  800,
  960,
  1280,
  1920,
];

/// 把任意像素宽度向上映射到最近的 [imageWidthBuckets] 档位。
int bucketImageWidth(int width) {
  if (width <= imageWidthBuckets.first) return imageWidthBuckets.first;
  for (final bucket in imageWidthBuckets) {
    if (width <= bucket) return bucket;
  }
  return imageWidthBuckets.last;
}

/// 布局宽度 × devicePixelRatio 后落到宽度桶。
int imageCacheWidth(double logicalWidth, double devicePixelRatio) {
  if (!logicalWidth.isFinite || logicalWidth <= 0) {
    return imageWidthBuckets.first;
  }
  final dpr = devicePixelRatio.isFinite && devicePixelRatio > 0
      ? devicePixelRatio
      : 1.0;
  return bucketImageWidth((logicalWidth * dpr).ceil());
}

/// 封面按 3:4 海报比例估算的磁盘缓存高度上限。
int? imageCacheHeightForWidth(int? width) {
  if (width == null) return null;
  return (width * 4 / 3).round();
}
