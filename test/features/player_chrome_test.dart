import 'package:chisa/core/theme/app_theme.dart';
import 'package:chisa/domain/entities/stream_source.dart';
import 'package:chisa/features/player/presentation/widgets/player_chrome.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

void main() {
  const sources = [
    StreamSource(url: 'https://cdn.test/1080p.mp4', quality: 1080),
    StreamSource(url: 'https://cdn.test/720p.mp4', quality: 720),
  ];

  Widget harness({
    required ValueListenable<VideoPlayerValue> value,
    ValueChanged<double>? onSpeed,
    ValueChanged<StreamSource>? onSource,
    VoidCallback? onReplay,
    bool fullscreen = false,
    double? dragPosition,
    int introSkipSeconds = 0,
    int outroSkipSeconds = 0,
    VoidCallback? onSkipIntro,
    VoidCallback? onSkipOutro,
  }) {
    return MaterialApp(
      theme: AppTheme.dark(),
      home: Scaffold(
        backgroundColor: Colors.black,
        body: PlayerChrome(
          valueListenable: value,
          title: '测试影片',
          sources: sources,
          source: sources[1],
          speed: 1.0,
          fullscreen: fullscreen,
          onBack: () {},
          onTogglePlay: () {},
          onReplay: onReplay ?? () {},
          onToggleFullscreen: () {},
          onSpeedSelected: onSpeed ?? (_) {},
          onDragChanged: (_) {},
          onDragEnd: (_) {},
          dragPosition: dragPosition,
          onSourceSelected: onSource ?? (_) {},
          introSkipSeconds: introSkipSeconds,
          outroSkipSeconds: outroSkipSeconds,
          onSkipIntro: onSkipIntro,
          onSkipOutro: onSkipOutro,
        ),
      ),
    );
  }

  testWidgets('播放控件渲染时间、画质与倍速菜单', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final value = ValueNotifier<VideoPlayerValue>(
      const VideoPlayerValue(
        duration: Duration(minutes: 24),
        position: Duration(minutes: 6),
        isInitialized: true,
        isPlaying: true,
      ),
    );
    addTearDown(value.dispose);

    double? selectedSpeed;
    StreamSource? selectedSource;

    await tester.pumpWidget(
      harness(
        value: value,
        onSpeed: (speed) => selectedSpeed = speed,
        onSource: (source) => selectedSource = source,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('测试影片'), findsOneWidget);
    expect(find.text('06:00 / 24:00'), findsOneWidget);
    expect(find.text('720p'), findsNWidgets(2));

    await tester.tap(find.text('1x'));
    await tester.pumpAndSettle();
    expect(find.text('0.5x'), findsOneWidget);
    await tester.tap(find.text('2x'));
    await tester.pumpAndSettle();
    expect(selectedSpeed, 2.0);

    await tester.tap(find.text('720p').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('1080p'));
    await tester.pumpAndSettle();
    expect(selectedSource?.quality, 1080);
  });

  testWidgets('全屏按钮与时间格式', (tester) async {
    final value = ValueNotifier<VideoPlayerValue>(
      const VideoPlayerValue(
        duration: Duration(hours: 1, minutes: 2, seconds: 3),
        position: Duration(seconds: 5),
        isInitialized: true,
      ),
    );
    addTearDown(value.dispose);

    await tester.pumpWidget(harness(value: value, fullscreen: true));
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.fullscreen_exit_rounded), findsOneWidget);
    expect(find.text('00:05 / 1:02:03'), findsOneWidget);
    expect(formatDuration(const Duration(minutes: 9, seconds: 5)), '09:05');
  });

  testWidgets('拖动进度时时间跟随拖动位置', (tester) async {
    final value = ValueNotifier<VideoPlayerValue>(
      const VideoPlayerValue(
        duration: Duration(minutes: 24),
        position: Duration(minutes: 6),
        isInitialized: true,
        isPlaying: true,
      ),
    );
    addTearDown(value.dispose);

    await tester.pumpWidget(harness(value: value, dragPosition: 120000));
    await tester.pumpAndSettle();

    expect(find.text('02:00 / 24:00'), findsOneWidget);
  });

  testWidgets('播放结束显示重播按钮并回调', (tester) async {
    final value = ValueNotifier<VideoPlayerValue>(
      const VideoPlayerValue(
        duration: Duration(minutes: 24),
        position: Duration(minutes: 24),
        isInitialized: true,
        isCompleted: true,
      ),
    );
    addTearDown(value.dispose);

    var replayed = false;
    await tester.pumpWidget(
      harness(value: value, onReplay: () => replayed = true),
    );
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.replay_rounded), findsOneWidget);
    await tester.tap(find.byIcon(Icons.replay_rounded));
    expect(replayed, isTrue);
  });

  testWidgets('缓冲时显示加载指示而非播放按钮', (tester) async {
    final value = ValueNotifier<VideoPlayerValue>(
      const VideoPlayerValue(
        duration: Duration(minutes: 24),
        position: Duration(minutes: 6),
        isInitialized: true,
        isPlaying: true,
        isBuffering: true,
      ),
    );
    addTearDown(value.dispose);

    await tester.pumpWidget(harness(value: value));
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byIcon(Icons.play_arrow_rounded), findsNothing);
  });

  testWidgets('片头窗口内显示跳过片头并回调', (tester) async {
    final value = ValueNotifier<VideoPlayerValue>(
      const VideoPlayerValue(
        duration: Duration(minutes: 24),
        position: Duration(seconds: 4),
        isInitialized: true,
        isPlaying: true,
      ),
    );
    addTearDown(value.dispose);

    var skipped = 0;
    await tester.pumpWidget(
      harness(value: value, introSkipSeconds: 10, onSkipIntro: () => skipped++),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('skip-intro-action')), findsOneWidget);
    expect(find.text('跳過片頭'), findsOneWidget);
    await tester.tap(find.byKey(const Key('skip-intro-action')));
    await tester.pump();
    expect(skipped, 1);
    expect(find.byKey(const Key('skip-outro-action')), findsNothing);
  });

  testWidgets('片尾窗口内显示跳过片尾并回调', (tester) async {
    final value = ValueNotifier<VideoPlayerValue>(
      const VideoPlayerValue(
        duration: Duration(minutes: 24),
        position: Duration(minutes: 23, seconds: 52),
        isInitialized: true,
        isPlaying: true,
      ),
    );
    addTearDown(value.dispose);

    var skipped = 0;
    await tester.pumpWidget(
      harness(value: value, outroSkipSeconds: 20, onSkipOutro: () => skipped++),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('skip-outro-action')), findsOneWidget);
    expect(find.text('跳過片尾'), findsOneWidget);
    await tester.tap(find.byKey(const Key('skip-outro-action')));
    await tester.pump();
    expect(skipped, 1);
    expect(find.byKey(const Key('skip-intro-action')), findsNothing);
  });
}
