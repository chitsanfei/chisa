import 'dart:convert';
import 'dart:io';

import 'package:chisa/data/downloads/download_repository.dart';
import 'package:chisa/domain/entities/download_entry.dart';
import 'package:chisa/domain/entities/film.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/memory_key_value_store.dart';

void main() {
  late Directory directory;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('chisa_downloads_');
  });

  tearDown(() async {
    try {
      await directory.delete(recursive: true);
    } catch (_) {}
  });

  test('重启后按 .part 实际长度恢复为暂停状态', () async {
    final entry = _entry(status: DownloadStatus.downloading, totalBytes: 1000);
    final store = MemoryKeyValueStore({
      DownloadRepository.storageKey: jsonEncode([entry.toJson()]),
    });
    final part = File(
      '${directory.path}${Platform.pathSeparator}${entry.fileName}.part',
    );
    await part.writeAsBytes(List<int>.filled(500, 7));

    final repository = _repository(store, directory);
    final loaded = await repository.load();

    expect(loaded, hasLength(1));
    expect(loaded.single.status, DownloadStatus.paused);
    expect(loaded.single.bytesReceived, 500);
    expect(loaded.single.totalBytes, 1000);
  });

  test('从 .part 处用 Range 续传并完成最终文件', () async {
    final data = List<int>.generate(4096, (index) => index % 251);
    var requestedStart = -1;
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));

    server.listen((request) async {
      final range = request.headers.value(HttpHeaders.rangeHeader);
      final start = range == null
          ? 0
          : int.parse(RegExp(r'bytes=(\d+)-').firstMatch(range)!.group(1)!);
      requestedStart = start;
      request.response.statusCode = start > 0 ? 206 : 200;
      if (start > 0) {
        request.response.headers.set(
          HttpHeaders.contentRangeHeader,
          'bytes $start-${data.length - 1}/${data.length}',
        );
      }
      request.response.headers.contentLength = data.length - start;
      request.response.add(data.sublist(start));
      await request.response.close();
    });

    final entry = _entry(status: DownloadStatus.paused, totalBytes: 4096);
    final part = File(
      '${directory.path}${Platform.pathSeparator}${entry.fileName}.part',
    );
    await part.writeAsBytes(data.sublist(0, 2048));

    final repository = _repository(MemoryKeyValueStore(), directory);
    final completed = await repository.download(
      entry,
      url: 'http://127.0.0.1:${server.port}/video.mp4',
      cancelToken: CancelToken(),
    );

    expect(requestedStart, 2048);
    expect(completed.status, DownloadStatus.completed);
    expect(completed.bytesReceived, 4096);
    expect(completed.totalBytes, 4096);

    final finalFile = File(
      '${directory.path}${Platform.pathSeparator}${entry.fileName}',
    );
    expect(await finalFile.exists(), isTrue);
    expect(await finalFile.readAsBytes(), data);
    expect(await repository.totalBytes(), 4096);
    expect(await repository.localPath(completed), finalFile.path);
  });

  test('服务端忽略 Range 返回 200 时从零重写 .part', () async {
    final data = List<int>.generate(2048, (index) => (index * 3) % 251);
    var sawRange = false;
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));

    server.listen((request) async {
      sawRange = request.headers.value(HttpHeaders.rangeHeader) != null;
      request.response.statusCode = 200;
      request.response.headers.contentLength = data.length;
      request.response.add(data);
      await request.response.close();
    });

    final entry = _entry(status: DownloadStatus.paused, totalBytes: 2048);
    final part = File(
      '${directory.path}${Platform.pathSeparator}${entry.fileName}.part',
    );
    await part.writeAsBytes(List<int>.filled(1024, 9));

    final completed = await _repository(
      MemoryKeyValueStore(),
      directory,
    ).download(
      entry,
      url: 'http://127.0.0.1:${server.port}/video.mp4',
      cancelToken: CancelToken(),
    );

    expect(sawRange, isTrue);
    expect(completed.status, DownloadStatus.completed);
    expect(completed.bytesReceived, 2048);
    final finalFile = File(
      '${directory.path}${Platform.pathSeparator}${entry.fileName}',
    );
    expect(await finalFile.readAsBytes(), data);
  });

  test('坏数据与完成文件缺失时的状态回退', () async {
    final store = MemoryKeyValueStore({
      DownloadRepository.storageKey: '[{"film":{"id":""}}, 42, "x"]',
    });
    final repository = _repository(store, directory);
    expect(await repository.load(), isEmpty);

    final completed = _entry(status: DownloadStatus.completed, totalBytes: 10);
    final withMissing = MemoryKeyValueStore({
      DownloadRepository.storageKey: jsonEncode([completed.toJson()]),
    });
    final loaded = await DownloadRepository(
      store: withMissing,
      directory: () async => directory,
    ).load();
    // 最终文件不存在时不再显示「已下载」，避免点开才发现播不了。
    expect(loaded.single.status, DownloadStatus.failed);
    expect(loaded.single.error, contains('文件已丢失'));
    expect(
      await DownloadRepository(
        store: withMissing,
        directory: () async => directory,
      ).localPath(loaded.single),
      isNull,
    );
  });
}

DownloadRepository _repository(MemoryKeyValueStore store, Directory directory) {
  return DownloadRepository(store: store, directory: () async => directory);
}

DownloadEntry _entry({
  required DownloadStatus status,
  required int totalBytes,
}) {
  return DownloadEntry(
    film: const Film(
      id: '42',
      title: '测试影片',
      tags: ['tag'],
      durationMinutes: 10,
      artworkSeed: 7,
    ),
    quality: 720,
    status: status,
    totalBytes: totalBytes,
    createdAt: DateTime(2026, 12, 14),
  );
}
