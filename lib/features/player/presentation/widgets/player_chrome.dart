import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../../../../core/i18n/app_strings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../domain/entities/stream_source.dart';
import '../../../../shared/widgets/pressable.dart';

/// 播放器控件层。只依赖 [ValueListenable]，方便脱离平台插件做渲染测试。
class PlayerChrome extends StatelessWidget {
  const PlayerChrome({
    super.key,
    required this.valueListenable,
    required this.title,
    required this.sources,
    required this.source,
    required this.speed,
    required this.fullscreen,
    required this.onBack,
    required this.onTogglePlay,
    required this.onReplay,
    required this.onToggleFullscreen,
    required this.onSpeedSelected,
    required this.onDragChanged,
    required this.onDragEnd,
    required this.dragPosition,
    required this.onSourceSelected,
    this.locked = false,
    this.onToggleLock,
    this.introSkipSeconds = 0,
    this.outroSkipSeconds = 0,
    this.onSkipIntro,
    this.onSkipOutro,
    this.onScreenshot,
  });

  final ValueListenable<VideoPlayerValue> valueListenable;
  final String title;
  final List<StreamSource> sources;
  final StreamSource? source;
  final double speed;
  final bool fullscreen;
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
  final VoidCallback? onToggleLock;
  final int introSkipSeconds;
  final int outroSkipSeconds;
  final VoidCallback? onSkipIntro;
  final VoidCallback? onSkipOutro;
  final VoidCallback? onScreenshot;

  static const List<double> speeds = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0];

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final fade = Duration(milliseconds: reduceMotion ? 0 : 180);
    final strings = AppStrings.of(context);

    return ValueListenableBuilder<VideoPlayerValue>(
      valueListenable: valueListenable,
      builder: (context, value, _) {
        final duration = value.duration;
        final maxMs = duration.inMilliseconds.toDouble();
        final currentMs =
            dragPosition ??
            value.position.inMilliseconds.toDouble().clamp(0.0, maxMs);
        final remaining = duration - value.position;
        final showIntroAction =
            onSkipIntro != null &&
            introSkipSeconds > 0 &&
            !value.isCompleted &&
            value.position < Duration(seconds: introSkipSeconds);
        final showOutroAction =
            onSkipOutro != null &&
            outroSkipSeconds > 0 &&
            !value.isCompleted &&
            duration > Duration.zero &&
            remaining > Duration.zero &&
            remaining <= Duration(seconds: outroSkipSeconds);

        return Stack(
          fit: StackFit.expand,
          children: [
            // 渐变只是视觉层；不包 IgnorePointer 时 BoxDecoration 会命中整个
            // 屏幕，把下方的单击与竖直手势全部吃掉。
            const IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0xB3000000),
                      Colors.transparent,
                      Colors.transparent,
                      Color(0xCC000000),
                    ],
                    stops: [0.0, 0.28, 0.62, 1.0],
                  ),
                ),
              ),
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
                  child: Row(
                    children: [
                      PlayerRoundButton(
                        icon: Icons.arrow_back_rounded,
                        onTap: onBack,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      _SpeedMenu(speed: speed, onSelected: onSpeedSelected),
                      const SizedBox(width: 8),
                      if (sources.length > 1 && source != null)
                        _QualityMenu(
                          sources: sources,
                          source: source!,
                          onSelected: onSourceSelected,
                        ),
                      const SizedBox(width: 8),
                      if (fullscreen && onToggleLock != null) ...[
                        PlayerRoundButton(
                          icon: locked
                              ? Icons.lock_rounded
                              : Icons.lock_outline_rounded,
                          onTap: onToggleLock!,
                        ),
                        const SizedBox(width: 8),
                      ],
                      PlayerRoundButton(
                        icon: fullscreen
                            ? Icons.fullscreen_exit_rounded
                            : Icons.fullscreen_rounded,
                        onTap: onToggleFullscreen,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Center(
              child: value.isBuffering && value.isPlaying
                  ? const SizedBox(
                      width: 44,
                      height: 44,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.4,
                        color: Colors.white70,
                      ),
                    )
                  : Pressable(
                      onTap: value.isCompleted ? onReplay : onTogglePlay,
                      child: AnimatedOpacity(
                        opacity: value.isPlaying && !value.isCompleted ? 0 : 1,
                        duration: fade,
                        child: Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.black.withValues(alpha: 0.45),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.20),
                            ),
                          ),
                          child: Icon(
                            value.isCompleted
                                ? Icons.replay_rounded
                                : Icons.play_arrow_rounded,
                            size: 34,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (showIntroAction || showOutroAction)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Wrap(
                            alignment: WrapAlignment.end,
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              if (showIntroAction)
                                _SkipAction(
                                  key: const Key('skip-intro-action'),
                                  icon: Icons.skip_next_rounded,
                                  label: strings.skipIntroAction,
                                  onTap: onSkipIntro!,
                                ),
                              if (showOutroAction)
                                _SkipAction(
                                  key: const Key('skip-outro-action'),
                                  icon: Icons.skip_next_rounded,
                                  label: strings.skipOutroAction,
                                  onTap: onSkipOutro!,
                                ),
                            ],
                          ),
                        ),
                      SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          trackHeight: 2.5,
                          thumbShape: const RoundSliderThumbShape(
                            enabledThumbRadius: 5,
                          ),
                          overlayShape: const RoundSliderOverlayShape(
                            overlayRadius: 12,
                          ),
                          activeTrackColor: context.colors.accent,
                          inactiveTrackColor: Colors.white.withValues(
                            alpha: 0.22,
                          ),
                          thumbColor: context.colors.accent,
                        ),
                        child: Slider(
                          value: currentMs.clamp(0.0, maxMs <= 0 ? 1 : maxMs),
                          max: maxMs <= 0 ? 1 : maxMs,
                          onChangeStart: onDragChanged,
                          onChanged: onDragChanged,
                          onChangeEnd: (value) {
                            onDragEnd(Duration(milliseconds: value.round()));
                          },
                        ),
                      ),
                      Row(
                        children: [
                          PlayerRoundButton(
                            icon: value.isPlaying
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                            onTap: onTogglePlay,
                            size: 40,
                          ),
                          const SizedBox(width: 10),
                          Text(
                            '${formatDuration(Duration(milliseconds: currentMs.round()))}'
                            ' / ${formatDuration(duration)}',
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.white.withValues(alpha: 0.72),
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                          const Spacer(),
                          if (source != null)
                            Text(
                              source!.label,
                              style: TextStyle(
                                fontSize: 10.5,
                                color: Colors.white.withValues(alpha: 0.55),
                              ),
                            ),
                          if (onScreenshot != null) ...[
                            const SizedBox(width: 8),
                            PlayerRoundButton(
                              key: const Key('player-screenshot'),
                              icon: Icons.photo_camera_outlined,
                              semanticLabel: strings.screenshot,
                              onTap: onScreenshot!,
                              size: 34,
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _SpeedMenu extends StatelessWidget {
  const _SpeedMenu({required this.speed, required this.onSelected});

  final double speed;
  final ValueChanged<double> onSelected;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<double>(
      color: const Color(0xFF1A1720),
      tooltip: AppStrings.of(context).playbackSpeed,
      initialValue: speed,
      onSelected: onSelected,
      itemBuilder: (context) => [
        for (final value in PlayerChrome.speeds)
          PopupMenuItem(
            value: value,
            child: Text(
              _speedLabel(value),
              style: TextStyle(
                fontSize: 13,
                color: value == speed ? context.colors.accent : Colors.white,
              ),
            ),
          ),
      ],
      child: _GlassChip(icon: Icons.speed_rounded, label: _speedLabel(speed)),
    );
  }
}

class _QualityMenu extends StatelessWidget {
  const _QualityMenu({
    required this.sources,
    required this.source,
    required this.onSelected,
  });

  final List<StreamSource> sources;
  final StreamSource source;
  final ValueChanged<StreamSource> onSelected;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<StreamSource>(
      color: const Color(0xFF1A1720),
      tooltip: AppStrings.of(context).qualityLabel,
      onSelected: onSelected,
      itemBuilder: (context) => [
        for (final item in sources)
          PopupMenuItem(
            value: item,
            child: Text(
              item.label,
              style: TextStyle(
                fontSize: 13,
                color: item.url == source.url
                    ? context.colors.accent
                    : Colors.white,
              ),
            ),
          ),
      ],
      child: _GlassChip(icon: Icons.high_quality_rounded, label: source.label),
    );
  }
}

class _SkipAction extends StatelessWidget {
  const _SkipAction({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: Colors.white),
            const SizedBox(width: 5),
            Text(
              label,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GlassChip extends StatelessWidget {
  const _GlassChip({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: Colors.white70),
          const SizedBox(width: 5),
          Text(label, style: const TextStyle(fontSize: 11)),
        ],
      ),
    );
  }
}

class PlayerRoundButton extends StatelessWidget {
  const PlayerRoundButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.size = 38,
    this.semanticLabel,
  });

  final IconData icon;
  final VoidCallback onTap;
  final double size;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      semanticLabel: semanticLabel,
      excludeChildSemantics: semanticLabel != null,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.black.withValues(alpha: 0.35),
          border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
        ),
        child: Icon(icon, size: size * 0.52, color: Colors.white),
      ),
    );
  }
}

/// 中央瞬时提示（双击快进 / 长按倍速）。
class PlayerGestureHint extends StatelessWidget {
  const PlayerGestureHint({
    super.key,
    required this.icon,
    required this.label,
    this.alignment = Alignment.center,
  });

  final IconData icon;
  final String label;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: alignment,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 48),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: Colors.white),
            const SizedBox(width: 8),
            Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String formatDuration(Duration duration) {
  final total = duration.inSeconds;
  final hours = total ~/ 3600;
  final minutes = (total % 3600) ~/ 60;
  final seconds = total % 60;
  final body =
      '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  return hours > 0 ? '$hours:$body' : body;
}

String _speedLabel(double value) {
  final text = value == value.roundToDouble()
      ? value.toStringAsFixed(0)
      : value.toStringAsFixed(2).replaceFirst(RegExp(r'0$'), '');
  return '${text}x';
}
