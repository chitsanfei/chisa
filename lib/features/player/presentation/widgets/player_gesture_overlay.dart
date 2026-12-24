import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../../../../domain/entities/stream_source.dart';
import 'player_chrome.dart';

/// 播放器手势 + 控件 + 瞬时提示的叠层。
///
/// 页面状态仍负责播放器生命周期；这里只做事件转发，方便单独调整触控与淡出。
class PlayerGestureOverlay extends StatelessWidget {
  const PlayerGestureOverlay({
    super.key,
    required this.controller,
    required this.controlsVisible,
    required this.title,
    required this.sources,
    required this.source,
    required this.speed,
    required this.fullscreen,
    required this.onTap,
    required this.onDoubleTapDown,
    required this.onDoubleTap,
    required this.onHoldStart,
    required this.onHoldEnd,
    required this.onBack,
    required this.onTogglePlay,
    required this.onReplay,
    required this.onToggleFullscreen,
    required this.onSpeedSelected,
    required this.onDragChanged,
    required this.onDragEnd,
    required this.dragPosition,
    required this.onSourceSelected,
    required this.locked,
    required this.onToggleLock,
    required this.onVerticalDragStart,
    required this.onVerticalDragUpdate,
    required this.onVerticalDragEnd,
    this.onHorizontalDragStart,
    this.onHorizontalDragUpdate,
    this.onHorizontalDragEnd,
    this.introSkipSeconds = 0,
    this.outroSkipSeconds = 0,
    this.onSkipIntro,
    this.onSkipOutro,
    this.onScreenshot,
    this.hintText,
    this.hintIcon = Icons.fast_forward_rounded,
    this.hintAlignment = Alignment.center,
  });

  final VideoPlayerController controller;
  final bool controlsVisible;
  final String title;
  final List<StreamSource> sources;
  final StreamSource? source;
  final double speed;
  final bool fullscreen;
  final VoidCallback onTap;
  final ValueChanged<Offset> onDoubleTapDown;
  final VoidCallback onDoubleTap;
  final VoidCallback onHoldStart;
  final VoidCallback onHoldEnd;
  final VoidCallback onBack;
  final VoidCallback onTogglePlay;
  final VoidCallback onReplay;
  final VoidCallback onToggleFullscreen;
  final ValueChanged<double> onSpeedSelected;
  final ValueChanged<double> onDragChanged;
  final ValueChanged<Duration> onDragEnd;
  final double? dragPosition;
  final ValueChanged<StreamSource> onSourceSelected;
  final bool locked;
  final VoidCallback onToggleLock;
  final void Function(Offset position, Size size) onVerticalDragStart;
  final void Function(Offset position, Size size) onVerticalDragUpdate;
  final VoidCallback onVerticalDragEnd;
  final void Function(Offset position, Size size)? onHorizontalDragStart;
  final void Function(Offset position, Size size)? onHorizontalDragUpdate;
  final VoidCallback? onHorizontalDragEnd;
  final int introSkipSeconds;
  final int outroSkipSeconds;
  final VoidCallback? onSkipIntro;
  final VoidCallback? onSkipOutro;
  final VoidCallback? onScreenshot;
  final String? hintText;
  final IconData hintIcon;
  final Alignment hintAlignment;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        return Stack(
          fit: StackFit.expand,
          children: [
            // 手势层放在控件下面：顶部按钮、进度条先拿到点击，
            // 空白处和拖动才落到这一层。
            GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: locked ? null : onTap,
              onDoubleTapDown: locked
                  ? null
                  : (details) => onDoubleTapDown(details.localPosition),
              onDoubleTap: locked ? null : onDoubleTap,
              onLongPressStart: locked ? null : (_) => onHoldStart(),
              onLongPressEnd: locked ? null : (_) => onHoldEnd(),
              onVerticalDragStart: locked
                  ? null
                  : (details) =>
                        onVerticalDragStart(details.localPosition, size),
              onVerticalDragUpdate: locked
                  ? null
                  : (details) =>
                        onVerticalDragUpdate(details.localPosition, size),
              onVerticalDragEnd: locked ? null : (_) => onVerticalDragEnd(),
              onHorizontalDragStart: locked || onHorizontalDragStart == null
                  ? null
                  : (details) =>
                        onHorizontalDragStart!(details.localPosition, size),
              onHorizontalDragUpdate: locked || onHorizontalDragUpdate == null
                  ? null
                  : (details) =>
                        onHorizontalDragUpdate!(details.localPosition, size),
              onHorizontalDragEnd: locked || onHorizontalDragEnd == null
                  ? null
                  : (_) => onHorizontalDragEnd!(),
              child: const SizedBox.expand(),
            ),
            AnimatedOpacity(
              opacity: controlsVisible ? 1 : 0,
              duration: Duration(milliseconds: reduceMotion ? 0 : 220),
              child: IgnorePointer(
                ignoring: !controlsVisible || locked,
                child: PlayerChrome(
                  valueListenable: controller,
                  title: title,
                  sources: sources,
                  source: source,
                  speed: speed,
                  fullscreen: fullscreen,
                  onBack: onBack,
                  onTogglePlay: onTogglePlay,
                  onReplay: onReplay,
                  onToggleFullscreen: onToggleFullscreen,
                  onSpeedSelected: onSpeedSelected,
                  onDragChanged: onDragChanged,
                  onDragEnd: onDragEnd,
                  dragPosition: dragPosition,
                  onSourceSelected: onSourceSelected,
                  locked: locked,
                  onToggleLock: onToggleLock,
                  introSkipSeconds: introSkipSeconds,
                  outroSkipSeconds: outroSkipSeconds,
                  onSkipIntro: onSkipIntro,
                  onSkipOutro: onSkipOutro,
                  onScreenshot: onScreenshot,
                ),
              ),
            ),
            if (hintText != null)
              Positioned.fill(
                child: IgnorePointer(
                  child: PlayerGestureHint(
                    icon: hintIcon,
                    label: hintText!,
                    alignment: hintAlignment,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
