import 'package:chisa/domain/entities/stream_source.dart';
import 'package:chisa/features/player/presentation/widgets/player_gesture_overlay.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

void main() {
  testWidgets('锁定后单击不再切换控件，解锁按钮仍可点', (tester) async {
    var taps = 0;
    var unlocked = 0;
    final controller = VideoPlayerController.networkUrl(
      Uri.parse('https://example.com/video.mp4'),
    );

    await tester.pumpWidget(
      _app(
        controller: controller,
        locked: true,
        controlsVisible: false,
        onTap: () => taps++,
      ),
    );

    await tester.tap(find.byType(PlayerGestureOverlay));
    await tester.pump();
    expect(taps, 0);

    await tester.pumpWidget(
      _app(
        controller: controller,
        locked: true,
        controlsVisible: false,
        onTap: () => taps++,
        lockButton: _UnlockButton(onTap: () => unlocked++),
      ),
    );
    await tester.tap(find.text('unlock'));
    await tester.pump();
    expect(unlocked, 1);
    expect(taps, 0);
  });

  testWidgets('锁定时顶部按钮照常收到点击，手势层不抢事件', (tester) async {
    var taps = 0;
    var backs = 0;
    final controller = VideoPlayerController.networkUrl(
      Uri.parse('https://example.com/video.mp4'),
    );

    await tester.pumpWidget(
      _app(
        controller: controller,
        locked: false,
        controlsVisible: true,
        onTap: () => taps++,
        onBack: () => backs++,
      ),
    );

    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await tester.pump();
    expect(backs, 1);
    expect(taps, 0);
  });

  testWidgets('控件可见时空白区域仍能单击与竖直拖动', (tester) async {
    var taps = 0;
    Offset? update;
    final controller = VideoPlayerController.networkUrl(
      Uri.parse('https://example.com/video.mp4'),
    );

    await tester.pumpWidget(
      _app(
        controller: controller,
        locked: false,
        controlsVisible: true,
        onTap: () => taps++,
        onVerticalUpdate: (position, size) => update = position,
      ),
    );

    await tester.tapAt(const Offset(200, 200));
    await tester.pump(const Duration(milliseconds: 350));
    expect(taps, 1);

    await tester.dragFrom(const Offset(200, 400), const Offset(0, -150));
    await tester.pump(const Duration(milliseconds: 350));
    expect(update, isNotNull);
  });

  testWidgets('竖直拖动转发给亮度/音量回调', (tester) async {
    Offset? start;
    Offset? update;
    var ended = 0;
    final controller = VideoPlayerController.networkUrl(
      Uri.parse('https://example.com/video.mp4'),
    );

    await tester.pumpWidget(
      _app(
        controller: controller,
        locked: false,
        controlsVisible: false,
        onTap: () {},
        onVerticalStart: (position, size) => start = position,
        onVerticalUpdate: (position, size) => update = position,
        onVerticalEnd: () => ended++,
      ),
    );

    await tester.dragFrom(const Offset(100, 400), const Offset(0, -200));
    await tester.pump(const Duration(milliseconds: 350));

    expect(start, isNotNull);
    expect(update, isNotNull);
    expect(ended, 1);
    expect(update!.dy, lessThan(start!.dy));
  });

  testWidgets('横向拖动转发给进度手势回调', (tester) async {
    Offset? start;
    Offset? update;
    var ended = 0;
    var vertical = 0;
    final controller = VideoPlayerController.networkUrl(
      Uri.parse('https://example.com/video.mp4'),
    );

    await tester.pumpWidget(
      _app(
        controller: controller,
        locked: false,
        controlsVisible: false,
        onTap: () {},
        onVerticalUpdate: (_, _) => vertical++,
        onHorizontalStart: (position, size) => start = position,
        onHorizontalUpdate: (position, size) => update = position,
        onHorizontalEnd: () => ended++,
      ),
    );

    await tester.dragFrom(const Offset(120, 400), const Offset(220, 0));
    await tester.pump(const Duration(milliseconds: 350));

    expect(start, isNotNull);
    expect(update, isNotNull);
    expect(ended, 1);
    expect(vertical, 0);
    expect(update!.dx, greaterThan(start!.dx));
  });
}

Widget _app({
  required VideoPlayerController controller,
  required bool locked,
  required bool controlsVisible,
  required VoidCallback onTap,
  VoidCallback? onBack,
  Widget? lockButton,
  void Function(Offset, Size)? onVerticalStart,
  void Function(Offset, Size)? onVerticalUpdate,
  VoidCallback? onVerticalEnd,
  void Function(Offset, Size)? onHorizontalStart,
  void Function(Offset, Size)? onHorizontalUpdate,
  VoidCallback? onHorizontalEnd,
}) {
  return MaterialApp(
    home: Scaffold(
      body: Stack(
        children: [
          PlayerGestureOverlay(
            controller: controller,
            controlsVisible: controlsVisible,
            title: '测试影片',
            sources: const [
              StreamSource(
                url: 'https://example.com/video-720p.mp4',
                quality: 720,
              ),
            ],
            source: const StreamSource(
              url: 'https://example.com/video-720p.mp4',
              quality: 720,
            ),
            speed: 1,
            fullscreen: true,
            onTap: onTap,
            onDoubleTapDown: (_) {},
            onDoubleTap: () {},
            onHoldStart: () {},
            onHoldEnd: () {},
            onBack: onBack ?? () {},
            onTogglePlay: () {},
            onReplay: () {},
            onToggleFullscreen: () {},
            onSpeedSelected: (_) {},
            onDragChanged: (_) {},
            onDragEnd: (_) {},
            dragPosition: null,
            onSourceSelected: (_) {},
            locked: locked,
            onToggleLock: () {},
            onVerticalDragStart: onVerticalStart ?? (_, _) {},
            onVerticalDragUpdate: onVerticalUpdate ?? (_, _) {},
            onVerticalDragEnd: onVerticalEnd ?? () {},
            onHorizontalDragStart: onHorizontalStart,
            onHorizontalDragUpdate: onHorizontalUpdate,
            onHorizontalDragEnd: onHorizontalEnd,
          ),
          if (lockButton != null)
            Positioned(top: 0, right: 0, child: lockButton),
        ],
      ),
    ),
  );
}

class _UnlockButton extends StatelessWidget {
  const _UnlockButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return TextButton(onPressed: onTap, child: const Text('unlock'));
  }
}
