import 'dart:io';

import 'package:flutter/painting.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import 'download_providers.dart';
import 'hanime_providers.dart';

class StorageUsage {
  const StorageUsage({
    this.imageBytes = 0,
    this.responseBytes = 0,
    this.downloadBytes = 0,
  });

  final int imageBytes;
  final int responseBytes;
  final int downloadBytes;

  int get total => imageBytes + responseBytes + downloadBytes;
}

/// 图片缓存目录（cached_network_image 的默认缓存）。
Future<Directory?> defaultImageCacheDirectory() async {
  final temporary = await getTemporaryDirectory();
  final directory = Directory(
    '${temporary.path}${Platform.pathSeparator}libCachedImageData',
  );
  return await directory.exists() ? directory : null;
}

final imageCacheDirectoryProvider = Provider<Future<Directory?> Function()>(
  (ref) => defaultImageCacheDirectory,
);

/// 「我的 → 存储」的三项占用：图片 / 响应缓存 / 离线下载。
final storageUsageProvider = FutureProvider<StorageUsage>((ref) async {
  final responseCache = ref.watch(responseCacheProvider);
  final downloads = ref.watch(downloadRepositoryProvider);
  final imageDirectory = ref.watch(imageCacheDirectoryProvider);

  final results = await Future.wait<int?>([
    _safeDirectorySize(imageDirectory),
    _safe(() => responseCache.diskSize()),
    _safe(downloads.totalBytes),
  ]);

  return StorageUsage(
    imageBytes: results[0] ?? 0,
    responseBytes: results[1] ?? 0,
    downloadBytes: results[2] ?? 0,
  );
});

/// 一键清理：只清图片与响应缓存，不碰收藏、历史与下载。
class StorageCleaner {
  StorageCleaner(this._ref);

  final Ref _ref;

  Future<void> clearCaches() async {
    try {
      await DefaultCacheManager().emptyCache();
    } catch (_) {
      // 缓存管理器不可用时至少清掉内存图。
    }
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();
    await _safe(() => _ref.read(responseCacheProvider).clear());
    _ref.invalidate(storageUsageProvider);
  }
}

final storageCleanerProvider = Provider<StorageCleaner>(
  (ref) => StorageCleaner(ref),
);

Future<int> _safeDirectorySize(Future<Directory?> Function() resolver) async {
  try {
    final directory = await resolver();
    if (directory == null) return 0;
    var total = 0;
    await for (final entity in directory.list(
      recursive: true,
      followLinks: false,
    )) {
      if (entity is! File) continue;
      try {
        total += await entity.length();
      } catch (_) {
        // 并发删除时跳过。
      }
    }
    return total;
  } catch (_) {
    return 0;
  }
}

Future<T?> _safe<T>(Future<T> Function() action) async {
  try {
    return await action();
  } catch (_) {
    return null;
  }
}
