import 'dart:async';
import 'dart:io';

import 'package:chisa/data/downloads/download_environment.dart';
import 'package:chisa/data/downloads/download_repository.dart';
import 'package:chisa/data/providers/download_providers.dart';
import 'package:chisa/data/providers/storage_providers.dart';
import 'package:chisa/domain/entities/download_entry.dart';
import 'package:chisa/domain/entities/film.dart';
import 'package:chisa/domain/entities/stream_source.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/memory_key_value_store.dart';

void main() {
  test('入队后用单条直链完成下载并写回完成态', () async {
    final repository = _FakeDownloadRepository();
    final container = _container(repository, environment: _FakeEnvironment());
    addTearDown(container.dispose);
    await container.read(downloadsProvider.future);
    await _flush();

    await container.read(downloadsProvider.notifier).enqueue(_film, _source);
    await _flush();

    expect(repository.downloadCalls, 1);
    expect(repository.lastUrl, _source.url);
    final entry = container.read(downloadsProvider).value!.single;
    expect(entry.status, DownloadStatus.completed);
    expect(entry.bytesReceived, 1000);
    expect(repository.saved.last.single.isCompleted, isTrue);
  });

  test('仅 Wi-Fi 且当前不是 Wi-Fi 时失败且不发请求', () async {
    final repository = _FakeDownloadRepository();
    final container = _container(
      repository,
      environment: _FakeEnvironment(wifi: false),
    );
    addTearDown(container.dispose);
    await container.read(downloadsProvider.future);
    await _flush();

    await container.read(downloadsProvider.notifier).enqueue(_film, _source);
    await _flush();

    expect(repository.downloadCalls, 0);
    final entry = container.read(downloadsProvider).value!.single;
    expect(entry.status, DownloadStatus.failed);
    expect(entry.error, contains('Wi-Fi'));
  });

  test('暂停与继续会让任务重新排队', () async {
    final repository = _FakeDownloadRepository(hold: true);
    final container = _container(repository, environment: _FakeEnvironment());
    addTearDown(container.dispose);
    await container.read(downloadsProvider.future);
    await _flush();

    await container.read(downloadsProvider.notifier).enqueue(_film, _source);
    await _flush();
    expect(repository.downloadCalls, 1);

    await container.read(downloadsProvider.notifier).pause(_film.id);
    repository.release();
    await _flush();
    expect(
      container.read(downloadsProvider).value!.single.status,
      DownloadStatus.paused,
    );

    await container.read(downloadsProvider.notifier).resume(_film.id);
    await _flush();
    expect(repository.downloadCalls, 2);
    expect(
      container.read(downloadsProvider).value!.single.status,
      DownloadStatus.completed,
    );
  });
}

ProviderContainer _container(
  DownloadRepository repository, {
  required DownloadEnvironment environment,
}) {
  return ProviderContainer(
    overrides: [
      keyValueStoreProvider.overrideWithValue(MemoryKeyValueStore()),
      downloadRepositoryProvider.overrideWithValue(repository),
      downloadEnvironmentProvider.overrideWithValue(environment),
    ],
  );
}

Future<void> _flush() => Future<void>.delayed(const Duration(milliseconds: 20));

const _film = Film(
  id: '42',
  title: '测试影片',
  tags: [],
  durationMinutes: 10,
  artworkSeed: 1,
);

const _source = StreamSource(
  url: 'https://cdn.test/video-720p.mp4',
  quality: 720,
);

class _FakeEnvironment implements DownloadEnvironment {
  _FakeEnvironment({this.wifi = true});

  final bool wifi;

  @override
  Future<int?> freeBytes() async => 10 * 1024 * 1024 * 1024;

  @override
  Future<bool> isWifi() async => wifi;

  @override
  Future<int?> probeSize(String url) async => 1000;
}

class _FakeDownloadRepository extends DownloadRepository {
  _FakeDownloadRepository({this.hold = false})
    : super(
        store: MemoryKeyValueStore(),
        directory: () async => Directory.systemTemp,
      );

  final bool hold;
  final List<List<DownloadEntry>> saved = [];
  final List<Completer<void>> _holds = [];
  int downloadCalls = 0;
  String? lastUrl;

  @override
  Future<List<DownloadEntry>> load() async => const [];

  @override
  Future<void> save(List<DownloadEntry> entries) async {
    saved.add(entries);
  }

  @override
  Future<DownloadEntry> download(
    DownloadEntry entry, {
    required String url,
    required CancelToken cancelToken,
    DownloadProgressCallback? onProgress,
  }) async {
    downloadCalls++;
    lastUrl = url;
    onProgress?.call(500, 1000, throttled: false);
    if (hold && downloadCalls == 1) {
      final completer = Completer<void>();
      _holds.add(completer);
      await completer.future;
    }
    if (cancelToken.isCancelled) {
      throw DioException.requestCancelled(
        requestOptions: RequestOptions(path: url),
        reason: 'paused',
      );
    }
    return entry.copyWith(
      status: DownloadStatus.completed,
      bytesReceived: 1000,
      totalBytes: 1000,
      clearError: true,
    );
  }

  void release() {
    for (final completer in _holds) {
      if (!completer.isCompleted) completer.complete();
    }
  }
}
