import 'dart:async';
import 'dart:io';

import 'package:chisa/data/cache/response_cache.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late DateTime now;

  ResponseCache memoryCache() {
    now = DateTime.utc(2026, 12, 5, 12);
    return ResponseCache(directoryResolver: () async => null, clock: () => now);
  }

  test('TTL 内命中，过期后返回 null，readStale 仍可取到', () async {
    final cache = memoryCache();
    await cache.write('home', '<html>cached</html>');

    expect(
      await cache.read('home', ttl: const Duration(minutes: 10)),
      isNotNull,
    );

    now = now.add(const Duration(minutes: 11));
    expect(await cache.read('home', ttl: const Duration(minutes: 10)), isNull);
    expect(await cache.readStale('home'), '<html>cached</html>');
  });

  test('磁盘缓存跨实例可读（同一目录）', () async {
    final directory = await Directory.systemTemp.createTemp('chisa-cache-test');
    addTearDown(() => directory.delete(recursive: true));

    final first = ResponseCache(directoryResolver: () async => directory);
    await first.write('search:test', '{"ok":true}');

    final second = ResponseCache(directoryResolver: () async => directory);
    expect(
      await second.read('search:test', ttl: const Duration(minutes: 5)),
      '{"ok":true}',
    );
  });

  test('同一 key 的并发 obtain 只请求一次', () async {
    final cache = memoryCache();
    final gate = Completer<String>();
    var calls = 0;

    Future<String> fetch() {
      calls++;
      return gate.future;
    }

    final first = cache.obtain(
      'home',
      ttl: const Duration(minutes: 10),
      fetch: fetch,
    );
    final second = cache.obtain(
      'home',
      ttl: const Duration(minutes: 10),
      fetch: fetch,
    );

    gate.complete('<html>one</html>');
    expect(await Future.wait([first, second]), [
      '<html>one</html>',
      '<html>one</html>',
    ]);
    expect(calls, 1);
  });

  group('磁盘上限', () {
    Future<Directory> tempDir() async {
      final directory = await Directory.systemTemp.createTemp(
        'chisa-cache-limit',
      );
      addTearDown(() => directory.delete(recursive: true));
      return directory;
    }

    List<File> cacheFiles(Directory directory) {
      return directory
          .listSync()
          .whereType<File>()
          .where((file) => file.path.endsWith('.json'))
          .toList();
    }

    test('写入超过条数上限时删除最旧的响应', () async {
      final directory = await tempDir();
      final cache = ResponseCache(
        directoryResolver: () async => directory,
        maxDiskEntries: 2,
      );

      for (var index = 0; index < 4; index++) {
        await cache.write('key:$index', 'body-$index');
        // 文件 mtime 有分辨率，错开一点保证排序稳定。
        await Future<void>.delayed(const Duration(milliseconds: 12));
      }

      final files = cacheFiles(directory);
      expect(files, hasLength(2));
      // 换一个实例从磁盘读，确认最新两条保留而最旧两条已删除。
      final restored = ResponseCache(directoryResolver: () async => directory);
      expect(
        await restored.read('key:3', ttl: const Duration(days: 1)),
        'body-3',
      );
      expect(
        await restored.read('key:2', ttl: const Duration(days: 1)),
        'body-2',
      );
      expect(
        await restored.read('key:0', ttl: const Duration(days: 1)),
        isNull,
      );
    });

    test('写入超过体积上限时按大小裁剪', () async {
      final directory = await tempDir();
      final cache = ResponseCache(
        directoryResolver: () async => directory,
        maxDiskBytes: 180,
      );

      for (var index = 0; index < 4; index++) {
        await cache.write('key:$index', 'x' * 64);
        await Future<void>.delayed(const Duration(milliseconds: 12));
      }

      final files = cacheFiles(directory);
      expect(files.length, lessThan(4));
      final total = files.fold<int>(0, (sum, file) => sum + file.lengthSync());
      expect(total, lessThanOrEqualTo(180));
    });

    test('启动清理会删掉历史遗留的超限文件', () async {
      final directory = await tempDir();
      for (var index = 0; index < 5; index++) {
        await File(
          '${directory.path}${Platform.pathSeparator}legacy-$index.json',
        ).writeAsString('{"savedAt":0,"body":"old"}');
        await Future<void>.delayed(const Duration(milliseconds: 12));
      }

      final cache = ResponseCache(
        directoryResolver: () async => directory,
        maxDiskEntries: 2,
      );
      await cache.prune();

      expect(cacheFiles(directory), hasLength(2));
    });

    test('启动清理后继续写入仍按上限淘汰最旧文件', () async {
      final directory = await tempDir();
      for (var index = 0; index < 5; index++) {
        await File(
          '${directory.path}${Platform.pathSeparator}legacy-$index.json',
        ).writeAsString('{"savedAt":0,"body":"old"}');
        await Future<void>.delayed(const Duration(milliseconds: 12));
      }

      final cache = ResponseCache(
        directoryResolver: () async => directory,
        maxDiskEntries: 2,
      );
      await cache.prune();
      await cache.write('fresh', 'new-body');

      expect(cacheFiles(directory), hasLength(2));
      final restored = ResponseCache(directoryResolver: () async => directory);
      expect(
        await restored.read('fresh', ttl: const Duration(days: 1)),
        'new-body',
      );
    });

    test('覆盖写入刷新新旧顺序并扣减旧的体积统计', () async {
      final directory = await tempDir();
      final cache = ResponseCache(
        directoryResolver: () async => directory,
        maxDiskEntries: 2,
        maxDiskBytes: 300,
      );

      await cache.write('key:0', 'a' * 100);
      await cache.write('key:1', 'b' * 100);
      await cache.write('key:0', 'c' * 180);

      expect(cacheFiles(directory), hasLength(1));
      final restored = ResponseCache(directoryResolver: () async => directory);
      expect(
        await restored.read('key:0', ttl: const Duration(days: 1)),
        'c' * 180,
      );
      expect(
        await restored.read('key:1', ttl: const Duration(days: 1)),
        isNull,
      );
    });

    test('并发写入仍遵守磁盘条数上限', () async {
      final directory = await tempDir();
      final cache = ResponseCache(
        directoryResolver: () async => directory,
        maxDiskEntries: 3,
      );

      await Future.wait([
        for (var index = 0; index < 12; index++)
          cache.write('parallel:$index', 'body-$index'),
      ]);

      expect(cacheFiles(directory), hasLength(3));
      final restored = ResponseCache(directoryResolver: () async => directory);
      for (var index = 9; index < 12; index++) {
        expect(
          await restored.read('parallel:$index', ttl: const Duration(days: 1)),
          'body-$index',
        );
      }
    });

    test('同进程多实例共享目录交错写入仍遵守条数上限', () async {
      final directory = await tempDir();
      final first = ResponseCache(
        directoryResolver: () async => directory,
        maxDiskEntries: 2,
      );
      final second = ResponseCache(
        directoryResolver: () async => Directory(directory.path),
        maxDiskEntries: 2,
      );

      await first.write('a', 'A');
      await first.write('b', 'B');
      await second.write('c', 'C');
      await first.write('d', 'D');

      expect(cacheFiles(directory), hasLength(2));
      final restored = ResponseCache(directoryResolver: () async => directory);
      expect(await restored.read('c', ttl: const Duration(days: 1)), 'C');
      expect(await restored.read('d', ttl: const Duration(days: 1)), 'D');
      expect(await restored.read('a', ttl: const Duration(days: 1)), isNull);
      expect(await restored.read('b', ttl: const Duration(days: 1)), isNull);
    });
  });

  group('内存上限', () {
    test('超过条数上限时淘汰最久未使用的条目', () async {
      now = DateTime.utc(2026, 12, 5, 12);
      final cache = ResponseCache(
        directoryResolver: () async => null,
        clock: () => now,
        maxMemoryEntries: 2,
        maxMemoryBytes: 1024,
      );

      await cache.write('a', 'A');
      await cache.write('b', 'B');
      // 读取 a 把它刷新为最近使用，b 成为最旧条目。
      expect(await cache.read('a', ttl: const Duration(minutes: 5)), 'A');
      await cache.write('c', 'C');

      expect(await cache.readStale('b'), isNull);
      expect(await cache.readStale('a'), 'A');
      expect(await cache.readStale('c'), 'C');
    });

    test('超过体积上限时淘汰旧条目，超大响应不留在内存', () async {
      now = DateTime.utc(2026, 12, 5, 12);
      final cache = ResponseCache(
        directoryResolver: () async => null,
        clock: () => now,
        maxMemoryEntries: 10,
        maxMemoryBytes: 60,
      );

      await cache.write('k1', 'a' * 30);
      await cache.write('k2', 'b' * 30);
      await cache.write('k3', 'c' * 30);

      expect(await cache.readStale('k1'), isNull);
      expect(await cache.readStale('k2'), 'b' * 30);
      expect(await cache.readStale('k3'), 'c' * 30);

      // 单条响应本身超过内存预算时不写入内存，也不挤掉已有条目。
      await cache.write('big', 'x' * 61);
      expect(await cache.readStale('big'), isNull);
      expect(await cache.readStale('k2'), 'b' * 30);
      expect(await cache.readStale('k3'), 'c' * 30);

      // clearMemory 重置字节统计，之后写入仍能正常命中。
      cache.clearMemory();
      await cache.write('after', 'y' * 30);
      expect(await cache.readStale('after'), 'y' * 30);
    });
  });
}
