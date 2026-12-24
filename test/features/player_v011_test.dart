import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:chisa/app/app_bootstrap.dart';
import 'package:chisa/core/player/frame_capture.dart';
import 'package:chisa/core/theme/app_theme.dart';
import 'package:chisa/data/providers/hanime_providers.dart';
import 'package:chisa/data/providers/history_providers.dart';
import 'package:chisa/data/providers/storage_providers.dart';
import 'package:chisa/domain/entities/film.dart';
import 'package:chisa/domain/entities/film_detail.dart';
import 'package:chisa/domain/entities/stream_source.dart';
import 'package:chisa/domain/entities/watch_history_entry.dart';
import 'package:chisa/domain/repositories/detail_repository.dart';
import 'package:chisa/domain/repositories/history_repository.dart';
import 'package:chisa/features/player/presentation/player_page.dart';
import 'package:chisa/features/player/presentation/widgets/player_chrome.dart';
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

  testWidgets('播放中切清晰度：保留进度、倍速与播放状态，旧控制器被释放', (tester) async {
    final platform = _MultiPlayerPlatform();
    VideoPlayerPlatform.instance = platform;
    final store = MemoryKeyValueStore({
      'chisa.playbackSettings.v1': '{"preferredQuality":720,"speed":1.25,"introSkipSeconds":0,"outroSkipSeconds":0}',
    });

    await tester.pumpWidget(_playerApp(store: store));
    await _pumpUntil(tester, () => platform.playing[1] == true);
    platform.positions[1] = const Duration(seconds: 83);
    await tester.pump(const Duration(milliseconds: 600));

    await tester.tap(find.byIcon(Icons.high_quality_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.tap(find.text('1080p').last);
    await _pumpUntil(
      tester,
      () =>
          platform.urls.length == 2 &&
          platform.playing[2] == true &&
          platform.disposed.contains(1),
    );

    expect(platform.urls[1], contains('1080p'));
    expect(platform.seeks[2], isNotEmpty);
    expect(platform.seeks[2]!.last.inSeconds, closeTo(83, 2));
    expect(platform.speeds[2], contains(1.25));
    expect(platform.playing[2], isTrue);
    expect(platform.playCalls[2], 1);
    expect(platform.disposed, contains(1));
    expect(find.text('1080p'), findsWidgets);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('暂停中切清晰度：仍暂停在新源的同一进度，不自动起播', (tester) async {
    final platform = _MultiPlayerPlatform();
    VideoPlayerPlatform.instance = platform;
    final store = MemoryKeyValueStore();

    await tester.pumpWidget(_playerApp(store: store));
    await _pumpUntil(tester, () => platform.playing[1] == true);
    platform.positions[1] = const Duration(seconds: 42);
    await tester.pump(const Duration(milliseconds: 600));

    await tester.tap(find.byIcon(Icons.pause_rounded));
    await _pumpUntil(tester, () => platform.playing[1] == false);
    await tester.pump(const Duration(milliseconds: 100));

    await tester.tap(find.byIcon(Icons.high_quality_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.tap(find.text('1080p').last);
    await _pumpUntil(
      tester,
      () =>
          platform.urls.length == 2 &&
          platform.seeks[2] != null &&
          platform.disposed.contains(1),
    );

    expect(platform.seeks[2]!.last.inSeconds, closeTo(42, 2));
    expect(platform.pauseCalls[2], greaterThanOrEqualTo(1));
    expect(platform.playing[2], isFalse);
    expect(platform.playCalls[2], 0);
    expect(platform.disposed, contains(1));

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('新源准备失败：保留旧源与原播放状态，不暂停仍在播放的旧控制器', (tester) async {
    final platform = _MultiPlayerPlatform()..fail1080 = true;
    VideoPlayerPlatform.instance = platform;
    final store = MemoryKeyValueStore();

    await tester.pumpWidget(_playerApp(store: store));
    await _pumpUntil(tester, () => platform.playing[1] == true);
    platform.positions[1] = const Duration(seconds: 70);
    await tester.pump(const Duration(milliseconds: 600));
    // video_player 在 initialize() 时会主动调用一次 pause；以切换前基线为准。
    final pauseBaseline = platform.pauseCalls[1]!;

    await tester.tap(find.byIcon(Icons.high_quality_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.tap(find.text('1080p').last);
    await _pumpUntil(
      tester,
      () => find.text('切換清晰度失敗，已保持目前播放').evaluate().isNotEmpty,
    );

    // 新源创建失败：旧控制器没有被暂停、释放或改写进度，也不进入整页错误态。
    expect(platform.playing[1], isTrue);
    expect(platform.pauseCalls[1], pauseBaseline);
    expect(platform.disposed, isNot(contains(1)));
    expect(platform.seeks[1] ?? const [], isEmpty);
    expect(find.byType(PlayerPage), findsOneWidget);
    expect(find.text('播放失敗，請稍後重試'), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('连续快速切换画质：丢弃过时的 1080p，只提交最后的 480p 并释放中间控制器', (tester) async {
    final platform = _MultiPlayerPlatform();
    VideoPlayerPlatform.instance = platform;
    final store = MemoryKeyValueStore();
    final gate = Completer<void>();
    platform.gate1080 = gate;

    await tester.pumpWidget(_playerApp(store: store));
    await _pumpUntil(tester, () => platform.playing[1] == true);
    await tester.pump(const Duration(milliseconds: 100));

    await tester.tap(find.byIcon(Icons.high_quality_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.tap(find.text('1080p').last);
    await _pumpUntil(tester, () => platform.urls.length == 2);

    // 1080p 还在准备时立刻选 480p，最终应只提交 480p。
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.byIcon(Icons.high_quality_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.tap(find.text('480p').last);
    await tester.pump(const Duration(milliseconds: 50));
    gate.complete();
    await _pumpUntil(
      tester,
      () =>
          platform.urls.length == 3 &&
          platform.playing[3] == true &&
          platform.disposed.contains(1) &&
          platform.disposed.contains(2),
    );

    expect(platform.urls[1], contains('1080p'));
    expect(platform.urls[2], contains('480p'));
    expect(platform.playing[2], isFalse);
    expect(platform.disposed, contains(1));
    expect(platform.disposed, contains(2));
    expect(platform.playing[3], isTrue);
    expect(find.text('480p'), findsWidgets);

    await tester.pumpWidget(const SizedBox());
  });

  for (final platformName in ['android', 'iOS']) {
    testWidgets('全屏播放器（$platformName）：左边缘右滑先退出全屏，不误退路由且不抢进度手势', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 700));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final platform = _MultiPlayerPlatform();
      VideoPlayerPlatform.instance = platform;
      final target = platformName == 'android'
          ? TargetPlatform.android
          : TargetPlatform.iOS;

      await tester.pumpWidget(_pushedPlayerApp(target: target));
      await tester.tap(find.byKey(const Key('open-player')));
      await _pumpUntil(tester, () => platform.playing[1] == true);
      // 等路由入场转场结束（播放中每 100ms 有位置轮询，不能 pumpAndSettle）。
      await tester.pump(const Duration(milliseconds: 900));

      // 进入全屏（直接触发按钮回调，避免依赖测试表面宽度）。
      final fullscreenButton = find.widgetWithIcon(
        PlayerRoundButton,
        Icons.fullscreen_rounded,
      );
      expect(fullscreenButton, findsOneWidget);
      tester.widget<PlayerRoundButton>(fullscreenButton).onTap();
      await tester.pump();
      expect(find.byIcon(Icons.fullscreen_exit_rounded), findsOneWidget);

      // 左边缘右滑：优先退出全屏，仍在播放页；没有触发进度 seek。
      await tester.dragFrom(const Offset(5, 300), const Offset(200, 0));
      await tester.pump();
      expect(find.byType(PlayerPage), findsOneWidget);
      expect(find.byIcon(Icons.fullscreen_rounded), findsOneWidget);
      expect(platform.seeks[1] ?? const [], isEmpty);

      // 页面中部横向拖动仍是播放进度手势。
      await tester.dragFrom(const Offset(400, 300), const Offset(200, 0));
      await tester.pump();
      expect(platform.seeks[1], isNotEmpty);

      // 非全屏时左边缘右滑返回父页面，且只退一层（父页面仍在）。
      await tester.dragFrom(const Offset(5, 300), const Offset(700, 0));
      await tester.pumpAndSettle();
      expect(find.byType(PlayerPage), findsNothing);
      expect(find.text('player-host'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('截图按钮调用真实帧流程，成功提示并清理临时文件', (tester) async {
    final platform = _MultiPlayerPlatform();
    VideoPlayerPlatform.instance = platform;
    final temp = await tester.runAsync(
      () => Directory.systemTemp.createTemp('chisa-player-shot-'),
    );
    expect(temp, isNotNull);
    addTearDown(() async {
      if (await temp!.exists()) await temp.delete(recursive: true);
    });
    final rgba = Uint8List.fromList([
      255,
      0,
      0,
      255,
      0,
      255,
      0,
      255,
      0,
      0,
      255,
      255,
      255,
      255,
      255,
      255,
    ]);
    String? savedPath;
    final capture = FrameCaptureService(
      supportedOverride: true,
      captureRaw: (_) async => RawFrame(width: 2, height: 2, rgba: rgba),
      resolveTempDirectory: () async => temp!,
      checkGalleryPermission: () async => true,
      putImage: (path) async {
        savedPath = path;
        expect(File(path).existsSync(), isTrue);
      },
    );

    await tester.pumpWidget(
      _playerApp(store: MemoryKeyValueStore(), frameCapture: capture),
    );
    await _pumpUntil(tester, () => platform.playing[1] == true);
    await tester.pump(const Duration(milliseconds: 100));

    final shot = find.byKey(const Key('player-screenshot'));
    expect(shot, findsOneWidget);
    await tester.tap(shot);
    await tester.pump();
    await _pumpUntil(tester, () => savedPath != null);
    await tester.pump();
    await _pumpUntil(tester, () => find.text('已儲存到相簿').evaluate().isNotEmpty);

    expect(savedPath, isNotNull);
    expect(File(savedPath!).existsSync(), isFalse);
    expect(savedPath, contains('chisa_frames'));

    await tester.pumpWidget(const SizedBox());
  });
}

Widget _playerApp({
  required MemoryKeyValueStore store,
  FrameCaptureService? frameCapture,
}) {
  return ProviderScope(
    overrides: [
      appBootstrapProvider.overrideWith(_NoopBootstrap.new),
      keyValueStoreProvider.overrideWithValue(store),
      historyRepositoryProvider.overrideWithValue(_MemoryHistoryRepository()),
      detailRepositoryProvider.overrideWithValue(_DetailRepository()),
    ],
    child: MaterialApp(
      home: PlayerPage(videoId: '42', frameCapture: frameCapture),
    ),
  );
}


Widget _pushedPlayerApp({required TargetPlatform target}) {
  return ProviderScope(
    overrides: [
      appBootstrapProvider.overrideWith(_NoopBootstrap.new),
      keyValueStoreProvider.overrideWithValue(MemoryKeyValueStore()),
      historyRepositoryProvider.overrideWithValue(_MemoryHistoryRepository()),
      detailRepositoryProvider.overrideWithValue(_DetailRepository()),
    ],
    child: MaterialApp(
      theme: AppTheme.light().copyWith(platform: target),
      home: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: TextButton(
              key: const Key('open-player'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const PlayerPage(videoId: '42'),
                ),
              ),
              child: const Text('player-host'),
            ),
          ),
        ),
      ),
    ),
  );
}

Future<void> _pumpUntil(WidgetTester tester, bool Function() condition) async {
  // fake async 不会推进真实 IO（截图落盘/删除）与事件订阅取消，
  // 每轮在真实事件循环里留一小段时间；慢速 CI 上不能只让出 0ms。
  final deadline = DateTime.now().add(const Duration(seconds: 8));
  for (var i = 0; i < 160 && !condition() && DateTime.now().isBefore(deadline); i++) {
    await tester.pump(const Duration(milliseconds: 50));
    if (!condition()) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
    }
  }
  expect(condition(), isTrue);
}

class _NoopBootstrap extends AppBootstrap {
  @override
  Future<void> build() async {}
}

class _MemoryHistoryRepository implements HistoryRepository {
  @override
  Future<List<WatchHistoryEntry>> load() async => const [];

  @override
  Future<List<WatchHistoryEntry>> upsert(WatchHistoryEntry entry) async => [
    entry,
  ];

  @override
  Future<List<WatchHistoryEntry>> remove(String filmId) async => const [];

  @override
  Future<void> clear() async {}
}

class _DetailRepository implements DetailRepository {
  @override
  Future<FilmDetail> fetchDetail(String videoId, {bool refresh = false}) async {
    return FilmDetail(
      film: const Film(
        id: '42',
        title: '测试影片',
        tags: [],
        durationMinutes: 30,
        artworkSeed: 1,
      ),
      sources: const [
        StreamSource(url: 'https://cdn.test/video-480p.mp4', quality: 480),
        StreamSource(url: 'https://cdn.test/video-720p.mp4', quality: 720),
        StreamSource(url: 'https://cdn.test/video-1080p.mp4', quality: 1080),
      ],
    );
  }
}

class _MultiPlayerPlatform extends VideoPlayerPlatform {
  static const _duration = Duration(minutes: 30);

  final List<String> urls = [];
  final Map<int, Duration> positions = {};
  final Map<int, List<Duration>> seeks = {};
  final Map<int, List<double>> speeds = {};
  final Map<int, bool> playing = {};
  final Map<int, int> playCalls = {};
  final Map<int, int> pauseCalls = {};
  final Set<int> disposed = {};
  bool fail1080 = false;
  Completer<void>? gate1080;
  int _nextId = 0;

  @override
  Future<void> init() async {}

  @override
  Future<int?> createWithOptions(VideoCreationOptions options) async {
    final uri = options.dataSource.uri ?? '';
    urls.add(uri);
    if (fail1080 && uri.contains('1080')) {
      throw Exception('network error');
    }
    if (gate1080 != null && uri.contains('1080')) {
      await gate1080!.future;
    }
    final id = ++_nextId;
    positions[id] = Duration.zero;
    playing[id] = false;
    playCalls[id] = 0;
    pauseCalls[id] = 0;
    return id;
  }

  final Map<int, StreamController<VideoEvent>> _events = {};

  @override
  Stream<VideoEvent> videoEventsFor(int playerId) {
    final controller = StreamController<VideoEvent>();
    _events[playerId] = controller;
    scheduleMicrotask(() {
      if (!controller.isClosed) {
        controller.add(
          VideoEvent(
            eventType: VideoEventType.initialized,
            duration: _duration,
            size: const Size(1280, 720),
            rotationCorrection: 0,
          ),
        );
      }
    });
    return controller.stream;
  }

  @override
  Future<void> setLooping(int playerId, bool looping) async {}

  @override
  Future<void> play(int playerId) async {
    playing[playerId] = true;
    playCalls[playerId] = (playCalls[playerId] ?? 0) + 1;
  }

  @override
  Future<void> pause(int playerId) async {
    playing[playerId] = false;
    pauseCalls[playerId] = (pauseCalls[playerId] ?? 0) + 1;
  }

  @override
  Future<void> setVolume(int playerId, double volume) async {}

  @override
  Future<void> setPlaybackSpeed(int playerId, double speed) async {
    (speeds[playerId] ??= []).add(speed);
  }

  @override
  Future<void> seekTo(int playerId, Duration position) async {
    (seeks[playerId] ??= []).add(position);
    positions[playerId] = position;
  }

  @override
  Future<Duration> getPosition(int playerId) async =>
      positions[playerId] ?? Duration.zero;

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
  Future<void> dispose(int playerId) async {
    disposed.add(playerId);
    await _events.remove(playerId)?.close();
  }
}
