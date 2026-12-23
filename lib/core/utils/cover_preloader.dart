import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/entities/film.dart';
import 'image_urls.dart';

/// 预热一张图片到 Flutter 的 ImageCache；测试可注入内存实现。
typedef CoverPrecache = Future<void> Function(
  ImageProvider provider,
  BuildContext context,
);

/// 按宽度桶预加载封面：与 `FilmArtwork` 使用同一组 provider / cacheKey / 宽度，
/// 后续列表滚动到卡片时直接命中内存缓存。
class CoverPreloader {
  CoverPreloader({CoverPrecache? precache})
    : _precache =
          precache ??
          ((provider, context) =>
              precacheImage(provider, context, onError: (_, _) {}));

  final CoverPrecache _precache;
  final Set<String> _warmed = {};

  /// 预加载 [films] 中前 [limit] 张有封面的图，返回本次新提交的数量。
  int preloadFilms(
    BuildContext context,
    Iterable<Film> films, {
    required double logicalWidth,
    int limit = 4,
  }) {
    if (limit <= 0) return 0;
    return preloadUrls(
      context,
      films.map((film) => film.coverUrl),
      logicalWidth: logicalWidth,
      limit: limit,
    );
  }

  /// 预加载 [urls] 中前 [limit] 张非空封面，返回本次新提交的数量。
  int preloadUrls(
    BuildContext context,
    Iterable<String?> urls, {
    required double logicalWidth,
    int limit = 4,
  }) {
    if (limit <= 0) return 0;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final bucket = imageCacheWidth(logicalWidth, dpr);
    final diskHeight = imageCacheHeightForWidth(bucket);
    var scheduled = 0;

    for (final url in urls) {
      if (scheduled >= limit) break;
      if (url == null || url.isEmpty) continue;
      final cacheKey = stableImageCacheKey(url);
      if (!_warmed.add('$cacheKey@$bucket')) continue;
      scheduled++;

      final provider = ResizeImage.resizeIfNeeded(
        bucket,
        null,
        CachedNetworkImageProvider(
          url,
          cacheKey: cacheKey,
          maxWidth: bucket,
          maxHeight: diskHeight,
        ),
      );
      unawaited(_precache(provider, context).catchError((_) {}));
    }
    return scheduled;
  }
}

final coverPreloaderProvider = Provider<CoverPreloader>(
  (ref) => CoverPreloader(),
);
