import 'dart:io';

import 'package:chisa/core/i18n/app_strings.dart';
import 'package:chisa/core/notifications/download_progress_notifier.dart';
import 'package:chisa/core/theme/app_theme.dart';
import 'package:chisa/data/downloads/download_environment.dart';
import 'package:chisa/data/downloads/download_repository.dart';
import 'package:chisa/data/providers/download_providers.dart';
import 'package:chisa/data/providers/hanime_providers.dart';
import 'package:chisa/data/providers/storage_providers.dart';
import 'package:chisa/domain/entities/download_entry.dart';
import 'package:chisa/domain/entities/film.dart';
import 'package:chisa/domain/entities/film_detail.dart';
import 'package:chisa/domain/entities/stream_source.dart';
import 'package:chisa/domain/repositories/detail_repository.dart';
import 'package:chisa/shared/widgets/download_progress_banner.dart';
import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:dio/dio.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/memory_key_value_store.dart';

void main() {
  test('瞬时网络失败自动重试并保留进度，最终完成', () async {
    final store = MemoryKeyValueStore();
    final repo = _ScriptedRepo(
      store,
      script: [_transientError()],
    );
    final progress = _RecordingProgressNotifier();
    final container = _container(
      repo,
      store: store,
      progress: progress,
      environment: _MutableEnvironment(),
    );
    addTearDown(container.dispose);
    await container.read(downloadsProvider.future);
    await _flush();

    await container.read(downloadsProvider.notifier).enqueue(_film, _source);
    await _flush();

    expect(repo.downloadCalls, 2);
    final entry = container.read(downloadsProvider).value!.single;
    expect(entry.status, DownloadStatus.completed);
    expect(repo.startedEntries[1].bytesReceived, 500);
    expect(entry.retryCount, 1);

    expect(progress.shown, isNotEmpty);
    expect(progress.shown.any((call) => call.content.contains('50%')), isTrue);
    expect(progress.cancels, greaterThan(0));
  });

  test('自动重试用尽后标记失败，手动重试会重抓直链并保留字节进度', () async {
    final store = MemoryKeyValueStore();
    final repo = _ScriptedRepo(
      store,
      script: [_transientError(), _transientError(), _forbiddenError()],
    );
    final detail = _FakeDetailRepository(
      sources: const [
        StreamSource(url: 'https://cdn.test/fresh-720p.mp4', quality: 720),
      ],
    );
    final container = _container(
      repo,
      store: store,
      detail: detail,
      environment: _MutableEnvironment(),
    );
    addTearDown(container.dispose);
    await container.read(downloadsProvider.future);
    await _flush();

    await container.read(downloadsProvider.notifier).enqueue(_film, _source);
    await _flush();

    expect(repo.downloadCalls, 3);
    var entry = container.read(downloadsProvider).value!.single;
    expect(entry.status, DownloadStatus.failed);
    expect(entry.retryCount, DownloadsNotifier.maxAutoRetries);
    expect(entry.error, isNotNull);
    expect(entry.bytesReceived, 500);

    await container.read(downloadsProvider.notifier).retry(_film.id);
    await _flush();

    expect(detail.calls, 1);
    expect(repo.downloadCalls, 4);
    expect(repo.urls.last, 'https://cdn.test/fresh-720p.mp4');
    expect(repo.startedEntries.last.bytesReceived, 500);
    entry = container.read(downloadsProvider).value!.single;
    expect(entry.status, DownloadStatus.completed);
    expect(entry.retryCount, 0);
  });

  test('仅 Wi-Fi 开关持久化；关闭后可在非 Wi-Fi 下下载', () async {
    final store = MemoryKeyValueStore({
      DownloadWifiOnlyNotifier.storageKey: 'false',
    });
    final repo = _ScriptedRepo(store);
    final container = ProviderContainer(
      overrides: [
        keyValueStoreProvider.overrideWithValue(store),
        downloadRepositoryProvider.overrideWithValue(repo),
        downloadEnvironmentProvider.overrideWithValue(
          _MutableEnvironment(wifi: false),
        ),
        downloadProgressNotifierProvider.overrideWithValue(
          _RecordingProgressNotifier(),
        ),
      ],
    );
    addTearDown(container.dispose);
    container.read(downloadWifiOnlyProvider);
    await _flush();
    expect(container.read(downloadWifiOnlyProvider), isFalse);

    await container.read(downloadsProvider.future);
    await _flush();
    await container.read(downloadsProvider.notifier).enqueue(_film, _source);
    await _flush();
    expect(repo.downloadCalls, 1);
    expect(
      container.read(downloadsProvider).value!.single.status,
      DownloadStatus.completed,
    );

    container.read(downloadWifiOnlyProvider.notifier).setEnabled(true);
    await _flush();
    expect(
      store.values[DownloadWifiOnlyNotifier.storageKey],
      'true',
    );
  });

  testWidgets('前台进度条显示当前下载标题与百分比', (tester) async {
    final entry = DownloadEntry(
      film: _film,
      quality: 720,
      status: DownloadStatus.downloading,
      bytesReceived: 420,
      totalBytes: 1000,
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          downloadsProvider.overrideWith(() => _StaticDownloads([entry])),
        ],
        child: MaterialApp(
          theme: AppTheme.dark(),
          locale: const Locale('zh', 'Hant'),
          supportedLocales: AppStrings.supportedLocales,
          localizationsDelegates: const [
            AppStrings.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: const Scaffold(body: DownloadProgressBanner()),
        ),
      ),
    );
    await tester.pump();

    expect(find.byKey(const Key('download-progress-banner')), findsOneWidget);
    expect(find.text('測試影片'), findsOneWidget);
    expect(find.text('下載中 42%'), findsOneWidget);
  });
}

ProviderContainer _container(
  DownloadRepository repository, {
  required MemoryKeyValueStore store,
  DownloadEnvironment? environment,
  DetailRepository? detail,
  DownloadProgressNotifier? progress,
}) {
  return ProviderContainer(
    overrides: [
      keyValueStoreProvider.overrideWithValue(store),
      downloadRepositoryProvider.overrideWithValue(repository),
      downloadEnvironmentProvider.overrideWithValue(
        environment ?? _MutableEnvironment(),
      ),
      downloadProgressNotifierProvider.overrideWithValue(
        progress ?? _RecordingProgressNotifier(),
      ),
      if (detail != null) detailRepositoryProvider.overrideWithValue(detail),
    ],
  );
}

Future<void> _flush() => Future<void>.delayed(const Duration(milliseconds: 30));

const _film = Film(
  id: '42',
  title: '測試影片',
  tags: ['剧情'],
  durationMinutes: 10,
  artworkSeed: 1,
);

const _source = StreamSource(
  url: 'https://cdn.test/video-720p.mp4',
  quality: 720,
);

DioException _transientError() {
  return DioException(
    requestOptions: RequestOptions(path: _source.url),
    type: DioExceptionType.connectionError,
    error: const SocketException('offline'),
  );
}

DioException _forbiddenError() {
  final options = RequestOptions(path: _source.url);
  return DioException(
    requestOptions: options,
    type: DioExceptionType.badResponse,
    response: Response<void>(requestOptions: options, statusCode: 403),
  );
}

class _MutableEnvironment implements DownloadEnvironment {
  _MutableEnvironment({this.wifi = true});

  bool wifi;

  @override
  Future<int?> freeBytes() async => 10 * 1024 * 1024 * 1024;

  @override
  Future<bool> isWifi() async => wifi;

  @override
  Future<int?> probeSize(String url) async => 1000;
}

class _ScriptedRepo extends DownloadRepository {
  _ScriptedRepo(MemoryKeyValueStore store, {List<Object> script = const []})
    : script = [...script],
      super(store: store, directory: () async => Directory.systemTemp);

  final List<Object> script;
  final List<List<DownloadEntry>> saved = [];
  final List<DownloadEntry> startedEntries = [];
  final List<String> urls = [];
  int downloadCalls = 0;

  @override
  Future<List<DownloadEntry>> load() async => const [];

  @override
  Future<void> save(List<DownloadEntry> entries) async {
    saved.add(List.of(entries));
  }

  @override
  Future<DownloadEntry> download(
    DownloadEntry entry, {
    required String url,
    required CancelToken cancelToken,
    DownloadProgressCallback? onProgress,
  }) async {
    downloadCalls++;
    urls.add(url);
    startedEntries.add(entry);
    if (script.isNotEmpty) {
      final next = script.removeAt(0);
      if (next is DioException) {
        onProgress?.call(500, 1000, throttled: false);
        throw next;
      }
    }
    onProgress?.call(500, 1000, throttled: false);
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
}

class _FakeDetailRepository implements DetailRepository {
  _FakeDetailRepository({required this.sources});

  final List<StreamSource> sources;
  int calls = 0;

  @override
  Future<FilmDetail> fetchDetail(String videoId, {bool refresh = false}) async {
    calls++;
    return FilmDetail(film: _film, sources: sources);
  }
}

class _RecordingProgressNotifier implements DownloadProgressNotifier {
  final List<({String title, String content, int received, int total})> shown =
      [];
  int cancels = 0;

  @override
  Future<void> showProgress({
    required String title,
    required String content,
    required int received,
    required int total,
  }) async {
    shown.add((
      title: title,
      content: content,
      received: received,
      total: total,
    ));
  }

  @override
  Future<void> cancel() async {
    cancels++;
  }
}

class _StaticDownloads extends DownloadsNotifier {
  _StaticDownloads(this.items);

  final List<DownloadEntry> items;

  @override
  Future<List<DownloadEntry>> build() async => items;
}
