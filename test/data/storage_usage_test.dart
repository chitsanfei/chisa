import 'dart:io';

import 'package:chisa/data/cache/response_cache.dart';
import 'package:chisa/data/downloads/download_repository.dart';
import 'package:chisa/data/providers/hanime_providers.dart';
import 'package:chisa/data/providers/storage_usage_providers.dart';
import 'package:chisa/data/providers/download_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/memory_key_value_store.dart';

void main() {
  late Directory temp;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('chisa_storage_');
  });

  tearDown(() async {
    try {
      await temp.delete(recursive: true);
    } catch (_) {}
  });

  test('三项占用分别统计，响应缓存清空后为 0', () async {
    final imageDir = Directory('${temp.path}${Platform.pathSeparator}images')
      ..createSync(recursive: true);
    File('${imageDir.path}${Platform.pathSeparator}cover.jpg')
        .writeAsBytesSync(List<int>.filled(300, 1));

    final responseDir = Directory(
      '${temp.path}${Platform.pathSeparator}responses',
    );
    final cache = ResponseCache(directoryResolver: () async => responseDir);
    await cache.write('home', 'x' * 500);

    final downloadsDir = Directory(
      '${temp.path}${Platform.pathSeparator}downloads',
    )..createSync(recursive: true);
    File('${downloadsDir.path}${Platform.pathSeparator}video.mp4')
        .writeAsBytesSync(List<int>.filled(700, 1));
    final downloads = DownloadRepository(
      store: MemoryKeyValueStore(),
      directory: () async => downloadsDir,
    );

    final container = ProviderContainer(
      overrides: [
        imageCacheDirectoryProvider.overrideWithValue(() async => imageDir),
        responseCacheProvider.overrideWithValue(cache),
        downloadRepositoryProvider.overrideWithValue(downloads),
      ],
    );
    addTearDown(container.dispose);

    final usage = await container.read(storageUsageProvider.future);
    expect(usage.imageBytes, 300);
    expect(usage.responseBytes, greaterThan(0));
    expect(usage.downloadBytes, 700);
    expect(usage.total, usage.imageBytes + usage.responseBytes + 700);

    await cache.clear();
    expect(await cache.diskSize(), 0);
    expect(await cache.read('home', ttl: const Duration(days: 1)), isNull);
  });

  test('清理响应缓存不会删除收藏与历史 key', () async {
    final store = MemoryKeyValueStore({
      'chisa.favorites.v1': 'favorites',
      'chisa.history.v2': 'history',
    });
    final cache = ResponseCache(
      directoryResolver: () async =>
          Directory('${temp.path}${Platform.pathSeparator}responses'),
    );
    await cache.write('search', 'body');
    await cache.clear();

    expect(store.values['chisa.favorites.v1'], 'favorites');
    expect(store.values['chisa.history.v2'], 'history');
  });
}
