import 'dart:convert';

import 'package:chisa/app/app_bootstrap.dart';
import 'package:chisa/core/platform/keep_awake.dart';
import 'package:chisa/data/downloads/download_repository.dart';
import 'package:chisa/data/providers/download_providers.dart';
import 'package:chisa/data/providers/hanime_providers.dart';
import 'package:chisa/data/providers/history_providers.dart';
import 'package:chisa/data/providers/storage_providers.dart';
import 'package:chisa/data/providers/watch_stats_providers.dart';
import 'package:chisa/data/repositories/local_watch_stats_repository.dart';
import 'package:chisa/domain/entities/download_entry.dart';
import 'package:chisa/domain/entities/film.dart';
import 'package:chisa/domain/entities/film_detail.dart';
import 'package:chisa/domain/entities/stream_source.dart';
import 'package:chisa/domain/entities/watch_history_entry.dart';
import 'package:chisa/domain/entities/watch_stats.dart';
import 'package:chisa/domain/repositories/detail_repository.dart';
import 'package:chisa/domain/repositories/history_repository.dart';
import 'package:chisa/features/player/presentation/player_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

import '../support/memory_key_value_store.dart';

void main() {
  late VideoPlayerPlatform original;

  setUp(() {
    original = VideoPlayerPlatform.instance;
  });

  tearDown(() {
    VideoPlayerPlatform.instance = original;
  });

  testWidgets('未传 t 时从历史 5:00 处续播', (tester) async {
    final platform = _FakeVideoPlayerPlatform();
    VideoPlayerPlatform.instance = platform;

    await tester.pumpWidget(
      _playerApp(
        store: MemoryKeyValueStore(),
        history: _MemoryHistoryRepository([
          _entry(position: const Duration(minutes: 5)),
        ]),
      ),
    );
    await _pumpUntil(tester, () => platform.seeks.isNotEmpty);

    expect(platform.seeks.single.inSeconds, closeTo(300, 2));
    expect(platform.playing, isTrue);
  });

  testWidgets('播放设置里的 1080P 与 1.5x 会应用到新播放', (tester) async {
    final platform = _FakeVideoPlayerPlatform();
    VideoPlayerPlatform.instance = platform;

    final store = MemoryKeyValueStore({
      'chisa.playbackSettings.v1': '{"preferredQuality":1080,"speed":1.5}',
    });

    await tester.pumpWidget(
      _playerApp(store: store, history: _MemoryHistoryRepository(const [])),
    );
    await _pumpUntil(tester, () => platform.speeds.isNotEmpty);

    expect(platform.urls.single, contains('1080'));
    expect(platform.speeds.last, 1.5);
  });

  testWidgets('已下载影片用本地文件播放，不请求详情页', (tester) async {
    final platform = _FakeVideoPlayerPlatform();
    VideoPlayerPlatform.instance = platform;

    await tester.pumpWidget(
      _playerApp(
        store: MemoryKeyValueStore(),
        history: _MemoryHistoryRepository(const []),
        downloads: [
          const DownloadEntry(
            film: Film(
              id: '42',
              title: '离线影片',
              tags: [],
              durationMinutes: 30,
              artworkSeed: 1,
            ),
            quality: 720,
            status: DownloadStatus.completed,
            bytesReceived: 1024,
            totalBytes: 1024,
          ),
        ],
        detailThrows: true,
      ),
    );
    await _pumpUntil(tester, () => platform.types.isNotEmpty);

    expect(platform.types.single, DataSourceType.file);
    expect(platform.urls.single, endsWith('42_720p.mp4'));
  });

  testWidgets('播放时开启常亮，暂停时关闭', (tester) async {
    final platform = _FakeVideoPlayerPlatform();
    VideoPlayerPlatform.instance = platform;
    final keepAwake = _FakeKeepAwake();

    await tester.pumpWidget(
      _playerApp(
        store: MemoryKeyValueStore(),
        history: _MemoryHistoryRepository(const []),
        keepAwake: keepAwake,
      ),
    );
    await _pumpUntil(tester, () => platform.playing);
    expect(keepAwake.calls, contains('enable'));

    // 切后台应立即暂停并熄灭屏幕常亮。
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await _pumpUntil(tester, () => keepAwake.calls.contains('disable'));
    expect(keepAwake.calls.last, 'disable');

    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('播放进度增量写入本周观看统计，拖动跳转不计入', (tester) async {
    final platform = _FakeVideoPlayerPlatform();
    VideoPlayerPlatform.instance = platform;
    final store = MemoryKeyValueStore();

    await tester.pumpWidget(
      _playerApp(
        store: store,
        history: _MemoryHistoryRepository(const []),
        watchStatsClock: () => DateTime(2026, 12, 16, 20),
      ),
    );
    await _pumpUntil(tester, () => platform.playing);

    // 第一次采样建立位置基准，之后每次前进 1 秒。
    await tester.pump(const Duration(milliseconds: 600));
    for (var second = 1; second <= 6; second++) {
      platform.position = Duration(seconds: second);
      await tester.pump(const Duration(milliseconds: 600));
    }
    // 拖动到 60 秒处不应被计为观看了 54 秒。
    platform.position = const Duration(seconds: 60);
    await tester.pump(const Duration(milliseconds: 600));

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump(const Duration(milliseconds: 100));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }

    final raw = store.values[watchStatsStorageKey];
    expect(raw, isNotNull);
    final data = WatchStatsData.fromJson(jsonDecode(raw!))!;
    final snapshot = WatchStatsSnapshot.fromData(
      data,
      now: DateTime(2026, 12, 16, 20),
    );
    expect(snapshot.weekSeconds, 6);
    expect(snapshot.categories.single.name, '');
    expect(snapshot.categories.single.seconds, 6);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('片头跳过设置会显示按钮并跳到设定秒数', (tester) async {
    final platform = _FakeVideoPlayerPlatform();
    VideoPlayerPlatform.instance = platform;
    final store = MemoryKeyValueStore({
      'chisa.playbackSettings.v1': '{"preferredQuality":720,"speed":1.0,"introSkipSeconds":10,"outroSkipSeconds":20}',
    });

    await tester.pumpWidget(
      _playerApp(store: store, history: _MemoryHistoryRepository(const [])),
    );
    await _pumpUntil(tester, () => platform.playing);
    await tester.pump(const Duration(milliseconds: 100));

    final skip = find.byKey(const Key('skip-intro-action'));
    expect(skip, findsOneWidget);
    await tester.tap(skip);
    await _pumpUntil(
      tester,
      () => platform.seeks.any((seek) => seek.inSeconds == 10),
    );
    expect(platform.seeks.any((seek) => seek.inSeconds == 10), isTrue);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('横向拖动会按手势距离跳转播放进度', (tester) async {
    final platform = _FakeVideoPlayerPlatform();
    VideoPlayerPlatform.instance = platform;

    await tester.pumpWidget(
      _playerApp(
        store: MemoryKeyValueStore(),
        history: _MemoryHistoryRepository(const []),
      ),
    );
    await _pumpUntil(tester, () => platform.playing);
    await tester.pump(const Duration(milliseconds: 100));

    await tester.dragFrom(const Offset(120, 300), const Offset(240, 0));
    await tester.pump(const Duration(milliseconds: 100));

    expect(platform.seeks, isNotEmpty);
    expect(platform.seeks.last, greaterThan(Duration.zero));
    expect(platform.seeks.last, lessThan(const Duration(minutes: 1)));

    await tester.pumpWidget(const SizedBox());
  });
}

Widget _playerApp({
  required MemoryKeyValueStore store,
  required HistoryRepository history,
  KeepAwake? keepAwake,
  List<DownloadEntry>? downloads,
  bool detailThrows = false,
  DateTime Function()? watchStatsClock,
}) {
  return ProviderScope(
    overrides: [
      appBootstrapProvider.overrideWith(_NoopBootstrap.new),
      keyValueStoreProvider.overrideWithValue(store),
      historyRepositoryProvider.overrideWithValue(history),
      detailRepositoryProvider.overrideWithValue(
        _DetailRepository(throws: detailThrows),
      ),
      if (keepAwake != null) keepAwakeProvider.overrideWithValue(keepAwake),
      if (watchStatsClock != null)
        watchStatsClockProvider.overrideWithValue(watchStatsClock),
      if (downloads != null) ...[
        downloadsProvider.overrideWith(() => _CompletedDownloads(downloads)),
        downloadRepositoryProvider.overrideWithValue(_FakeDownloadRepository()),
      ],
    ],
    child: const MaterialApp(home: PlayerPage(videoId: '42')),
  );
}

class _CompletedDownloads extends DownloadsNotifier {
  _CompletedDownloads(this.entries);

  final List<DownloadEntry> entries;

  @override
  Future<List<DownloadEntry>> build() async => entries;
}

class _FakeDownloadRepository extends DownloadRepository {
  _FakeDownloadRepository()
    : super(
        store: MemoryKeyValueStore(),
        directory: () async => throw UnsupportedError('test'),
      );

  @override
  Future<String?> localPath(DownloadEntry entry) async =>
      '/tmp/${entry.fileName}';
}

Future<void> _pumpUntil(WidgetTester tester, bool Function() condition) async {
  for (var i = 0; i < 40 && !condition(); i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
  expect(condition(), isTrue);
}

class _NoopBootstrap extends AppBootstrap {
  @override
  Future<void> build() async {}
}

WatchHistoryEntry _entry({required Duration position}) {
  return WatchHistoryEntry(
    film: const Film(
      id: '42',
      title: '测试影片',
      tags: [],
      durationMinutes: 30,
      artworkSeed: 1,
    ),
    position: position,
    duration: const Duration(minutes: 30),
    updatedAt: DateTime(2026, 12, 14),
  );
}

class _MemoryHistoryRepository implements HistoryRepository {
  _MemoryHistoryRepository(this.entries);

  List<WatchHistoryEntry> entries;

  @override
  Future<List<WatchHistoryEntry>> load() async => entries;

  @override
  Future<List<WatchHistoryEntry>> upsert(WatchHistoryEntry entry) async {
    entries = [entry, ...entries.where((existing) => existing.id != entry.id)];
    return entries;
  }

  @override
  Future<List<WatchHistoryEntry>> remove(String filmId) async {
    entries = entries.where((entry) => entry.id != filmId).toList();
    return entries;
  }

  @override
  Future<void> clear() async => entries = const [];
}

class _DetailRepository implements DetailRepository {
  _DetailRepository({this.throws = false});

  final bool throws;

  @override
  Future<FilmDetail> fetchDetail(String videoId, {bool refresh = false}) async {
    if (throws) throw StateError('detail should not be requested');
    return FilmDetail(
      film: const Film(
        id: '42',
        title: '测试影片',
        tags: [],
        durationMinutes: 30,
        artworkSeed: 1,
      ),
      sources: const [
        StreamSource(url: 'https://cdn.test/video-720p.mp4', quality: 720),
        StreamSource(url: 'https://cdn.test/video-1080p.mp4', quality: 1080),
      ],
    );
  }
}

class _FakeKeepAwake implements KeepAwake {
  final List<String> calls = [];

  @override
  Future<void> enable() async => calls.add('enable');

  @override
  Future<void> disable() async => calls.add('disable');
}

class _FakeVideoPlayerPlatform extends VideoPlayerPlatform {
  static const _duration = Duration(minutes: 30);

  final List<Duration> seeks = [];
  final List<double> speeds = [];
  final List<String?> urls = [];
  final List<DataSourceType> types = [];
  bool playing = false;
  Duration position = Duration.zero;

  @override
  Future<void> init() async {}

  @override
  Future<int?> createWithOptions(VideoCreationOptions options) async {
    urls.add(options.dataSource.uri);
    types.add(options.dataSource.sourceType);
    return 1;
  }

  @override
  Stream<VideoEvent> videoEventsFor(int playerId) async* {
    yield VideoEvent(
      eventType: VideoEventType.initialized,
      duration: _duration,
      size: const Size(1280, 720),
      rotationCorrection: 0,
    );
  }

  @override
  Future<void> setLooping(int playerId, bool looping) async {}

  @override
  Future<void> play(int playerId) async {
    playing = true;
  }

  @override
  Future<void> pause(int playerId) async {
    playing = false;
  }

  @override
  Future<void> setVolume(int playerId, double volume) async {}

  @override
  Future<void> setPlaybackSpeed(int playerId, double speed) async {
    speeds.add(speed);
  }

  @override
  Future<void> seekTo(int playerId, Duration position) async {
    seeks.add(position);
    this.position = position;
  }

  @override
  Future<Duration> getPosition(int playerId) async => position;

  @override
  Widget buildViewWithOptions(VideoViewOptions options) => const SizedBox();

  @override
  Future<void> setMixWithOthers(bool mixWithOthers) async {}

  @override
  Future<void> setPreventsDisplaySleepDuringVideoPlayback(
    int playerId,
    bool preventsDisplaySleepDuringVideoPlayback,
  ) async {}

  @override
  Future<void> dispose(int playerId) async {}
}
