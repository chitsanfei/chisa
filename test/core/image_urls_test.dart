import 'package:chisa/core/utils/image_urls.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('缓存 key 去掉会变化的 secure 参数', () {
    expect(
      stableImageCacheKey('https://img.test/a.jpg?secure=abc&v=1'),
      'https://img.test/a.jpg?v=1',
    );
    expect(
      stableImageCacheKey('https://img.test/a.jpg?secure=abc'),
      'https://img.test/a.jpg',
    );
    expect(
      stableImageCacheKey('https://img.test/a.jpg'),
      'https://img.test/a.jpg',
    );
  });

  test('宽度桶单调不减且不缩小请求宽度', () {
    for (var i = 1; i < imageWidthBuckets.length; i++) {
      expect(imageWidthBuckets[i], greaterThan(imageWidthBuckets[i - 1]));
    }
    for (final width in [0, 1, 160, 161, 264, 320, 396, 480, 1170, 5000]) {
      final bucket = bucketImageWidth(width);
      expect(bucket, greaterThanOrEqualTo(width.clamp(0, 1920)));
      expect(imageWidthBuckets, contains(bucket));
    }
    expect(bucketImageWidth(0), 160);
    expect(bucketImageWidth(160), 160);
    expect(bucketImageWidth(161), 240);
    expect(bucketImageWidth(264), 320);
    expect(bucketImageWidth(396), 480);
    expect(bucketImageWidth(1170), 1280);
    expect(bucketImageWidth(9999), 1920);
  });

  test('布局宽度按 DPR 落到同一宽度桶', () {
    expect(imageCacheWidth(132, 2), 320);
    expect(imageCacheWidth(132, 2.4), 320);
    expect(imageCacheWidth(132, 2.5), 480);
    expect(imageCacheWidth(132, 2.75), 480);
    expect(imageCacheWidth(132, 3), 480);
    expect(imageCacheWidth(390, 3), 1280);
    expect(imageCacheWidth(double.infinity, 3), 160);
    expect(imageCacheWidth(0, 3), 160);
    expect(imageCacheWidth(132, 0), 160);
    expect(imageCacheHeightForWidth(480), 640);
    expect(imageCacheHeightForWidth(null), isNull);
  });
}
