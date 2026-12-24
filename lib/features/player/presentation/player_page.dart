import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../../../core/observability/error_reporter.dart';
import '../../../core/i18n/app_strings.dart';
import '../../../core/platform/keep_awake.dart';
import '../../../core/platform/playback_controls.dart';
import '../../../core/player/frame_capture.dart';
import '../../../core/settings/playback_settings.dart';
import '../../../core/watch_stats/watch_time_tracker.dart';
import '../../../data/providers/content_providers.dart';
import '../../../data/providers/download_providers.dart';
import '../../../data/providers/hanime_providers.dart';
import '../../../data/providers/history_providers.dart';
import '../../../data/providers/watch_stats_providers.dart';
import '../../../data/remote/hanime_exception.dart';
import '../../../domain/entities/download_entry.dart';
import '../../../domain/entities/film_detail.dart';
import '../../../domain/entities/stream_source.dart';
import '../../../shared/hanime_error_copy.dart';
import '../../cloudflare/cloudflare_verifier.dart';
import 'widgets/player_chrome.dart';
import 'widgets/player_gesture_overlay.dart';
import 'widgets/player_surface.dart';

class PlayerPage extends ConsumerStatefulWidget {
  const PlayerPage({
    super.key,
    required this.videoId,
    this.initialPosition,
    this.frameCapture,
  });

  final String videoId;
  final Duration? initialPosition;
  final FrameCaptureService? frameCapture;

  @override
  ConsumerState<PlayerPage> createState() => _PlayerPageState();
}

class _PlayerPageState extends ConsumerState<PlayerPage>
    with WidgetsBindingObserver {
  VideoPlayerController? _controller;
  FilmDetail? _detail;
  StreamSource? _source;
  List<StreamSource> _sources = const [];

  bool _loading = true;
  bool _switchRunning = false;
  StreamSource? _pendingSwitch;
  bool _controlsVisible = true;
  bool _fullscreen = false;
  double _speed = 1.0;
  HanimeErrorCopy? _error;
  Timer? _hideTimer;
  Timer? _hintTimer;
  double? _dragPosition;
  double? _horizontalDragPosition;
  bool _horizontalGestureReady = false;
  double _horizontalStartX = 0;
  Duration _horizontalStartPosition = Duration.zero;

  Duration? _resumeAt;
  DateTime? _lastHistorySave;
  HistoryNotifier? _historyNotifier;
  bool _wasPlaying = false;

  final WatchTimeTracker _watchTracker = WatchTimeTracker();
  WatchStatsNotifier? _watchStatsNotifier;
  String _watchCategory = '';

  KeepAwakeController? _keepAwake;
  PlaybackControls? _playbackControls;
  late final FrameCaptureService _frameCapture;

  bool _locked = false;
  bool _gestureIsBrightness = true;
  bool _gestureReady = false;
  double? _gestureStartValue;
  double _verticalStartY = 0;
  double _verticalHeight = 1;

  String? _hintText;
  IconData _hintIcon = Icons.fast_forward_rounded;
  Alignment _hintAlignment = Alignment.center;
  double? _doubleTapX;
  double _speedBeforeHold = 1.0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _frameCapture = widget.frameCapture ?? FrameCaptureService();
    _resumeAt = widget.initialPosition;
    _speed = ref.read(playbackSettingsProvider).speed;
    _keepAwake = KeepAwakeController(ref.read(keepAwakeProvider));
    _playbackControls = ref.read(playbackControlsProvider);
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _saveHistoryNow(force: true);
    _flushWatchStats();
    _setKeepAwake(false);
    unawaited(_playbackControls?.resetBrightness() ?? Future<void>.value());
    WidgetsBinding.instance.removeObserver(this);
    _hideTimer?.cancel();
    _hintTimer?.cancel();
    _controller?.removeListener(_onPlayerTick);
    _controller?.dispose();
    if (_fullscreen) {
      unawaited(
        SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]),
      );
      unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      _controller?.pause();
      _setKeepAwake(false);
      _saveHistoryNow(force: true);
      _flushWatchStats();
      return;
    }
    if (_controller?.value.isPlaying ?? false) {
      _setKeepAwake(true);
    }
  }

  /// 屏幕常亮跟随播放状态；切后台、暂停、出错和销毁都要熄灭。
  void _setKeepAwake(bool enabled) {
    final keepAwake = _keepAwake;
    if (keepAwake == null) return;
    unawaited(keepAwake.setEnabled(enabled));
  }

  void _onPlayerTick() {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;

    final isPlaying = controller.value.isPlaying;
    final justPaused = _wasPlaying && !isPlaying;
    _wasPlaying = isPlaying;
    _setKeepAwake(isPlaying);

    // 暂停是低频且关键的事件，立即落盘；播放/seek 仍走 8 秒节流。
    _saveHistoryNow(force: justPaused);
    _trackWatchTime(controller.value);
  }

  /// 按播放进度增量累计观看时长；跳转 / 拖动的跳跃不计入。
  void _trackWatchTime(VideoPlayerValue value) {
    final detail = _detail;
    if (detail == null || !value.isInitialized) return;
    final tags = detail.film.tags;
    _watchCategory = tags.isEmpty ? '' : tags.first;
    final seconds = _watchTracker.observe(
      position: value.position,
      playing: value.isPlaying,
    );
    if (seconds != null) _flushWatchStats(seconds);
  }

  void _flushWatchStats([int? seconds]) {
    final amount = seconds ?? _watchTracker.flush();
    if (amount == null || amount <= 0) return;
    final notifier = _watchStatsNotifier;
    if (notifier == null) return;
    try {
      unawaited(
        notifier
            .record(category: _watchCategory, seconds: amount)
            .catchError((_) {}),
      );
    } catch (_) {
      // 统计写入失败不影响播放。
    }
  }

  /// 历史非关键路径：失败静默，不打断播放。
  void _saveHistoryNow({bool force = false}) {
    final controller = _controller;
    final detail = _detail;
    final notifier = _historyNotifier;
    if (controller == null ||
        !controller.value.isInitialized ||
        detail == null ||
        notifier == null) {
      return;
    }

    final now = DateTime.now();
    if (!force &&
        _lastHistorySave != null &&
        now.difference(_lastHistorySave!) < const Duration(seconds: 8)) {
      return;
    }
    _lastHistorySave = now;

    unawaited(
      notifier
          .record(
            film: detail.film,
            position: controller.value.position,
            duration: controller.value.duration,
          )
          .catchError((_) {}),
    );
  }

  Future<void> _load({bool refresh = false}) async {
    _hideTimer?.cancel();
    _flushWatchStats();
    _watchTracker.reset();
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      // 未显式传入 t 时用本机历史兜底，保证详情/深链进入也能续播。
      var resume = _resumeAt;
      if (resume == null) {
        try {
          await ref.read(historyProvider.future);
        } catch (_) {
          // 历史读取失败不阻塞播放。
        }
        resume = ref.read(resumePositionProvider(widget.videoId));
      }

      final settings = ref.read(playbackSettingsProvider);
      _speed = settings.speed;

      // 已下载的影片优先用本机文件，飞行模式下也能直接出画面。
      final local = await _downloadedSource();
      final repository = ref.read(detailRepositoryProvider);
      late FilmDetail detail;
      late List<StreamSource> sources;
      late (VideoPlayerController, StreamSource) prepared;

      if (local != null) {
        detail = FilmDetail(film: local.$1.film, sources: [local.$2]);
        sources = [local.$2];
        prepared = await _prepare(local.$2);
      } else {
        detail = refresh
            ? await repository.fetchDetail(widget.videoId, refresh: true)
            : await ref.read(filmDetailProvider(widget.videoId).future);

        sources = detail.playableSources();
        if (sources.isEmpty) {
          detail = await repository.fetchDetail(widget.videoId, refresh: true);
          sources = detail.playableSources();
        }
        if (sources.isEmpty) {
          throw const HanimeException(HanimeErrorCode.sourceExpired);
        }

        try {
          prepared = await _prepare(_pick(sources, settings.preferredQuality));
        } catch (_) {
          // CDN 直链可能刚过期：强制重抓 watch 页一次。
          final fresh = await repository.fetchDetail(
            widget.videoId,
            refresh: true,
          );
          final freshSources = fresh.playableSources();
          if (freshSources.isEmpty) rethrow;
          detail = fresh;
          sources = freshSources;
          prepared = await _prepare(
            _pick(freshSources, settings.preferredQuality),
          );
        }
      }

      if (!mounted) {
        await prepared.$1.dispose();
        return;
      }

      final controller = prepared.$1;
      _resumeAt = null;

      final old = _controller;
      old?.removeListener(_onPlayerTick);
      await old?.dispose();
      _controller = controller;
      _detail = detail;
      _sources = sources;
      _source = prepared.$2;
      _historyNotifier = ref.read(historyProvider.notifier);
      _watchStatsNotifier = ref.read(watchStatsProvider.notifier);
      _watchTracker.reset();
      final tags = detail.film.tags;
      _watchCategory = tags.isEmpty ? '' : tags.first;
      controller.addListener(_onPlayerTick);

      if (resume != null &&
          resume > Duration.zero &&
          resume < controller.value.duration - const Duration(seconds: 2)) {
        await controller.seekTo(resume);
      }

      setState(() => _loading = false);
      await controller.setPlaybackSpeed(_speed);
      await controller.play();
      _setKeepAwake(true);
      _scheduleHide();
    } catch (error, stack) {
      unawaited(_controller?.pause());
      _setKeepAwake(false);
      AppErrorReporter.instance.report(
        error,
        stack,
        category: ErrorCategory.playback,
        context: {'stage': 'load', 'videoId': widget.videoId},
      );
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = hanimeErrorCopy(error, fallback: '播放失败，请稍后重试');
      });
    }
  }

  Future<(DownloadEntry, StreamSource)?> _downloadedSource() async {
    try {
      await ref.read(downloadsProvider.future);
      final entry = ref.read(completedDownloadProvider(widget.videoId));
      if (entry == null) return null;
      final path = await ref.read(downloadRepositoryProvider).localPath(entry);
      if (path == null) return null;
      return (
        entry,
        StreamSource(url: path, quality: entry.quality, localPath: path),
      );
    } catch (_) {
      // 下载元数据不可用时退回在线播放。
      return null;
    }
  }

  Future<(VideoPlayerController, StreamSource)> _prepare(
    StreamSource source,
  ) async {
    final localPath = source.localPath;
    final controller = localPath != null
        ? VideoPlayerController.file(File(localPath))
        : VideoPlayerController.networkUrl(Uri.parse(source.url));
    try {
      await controller.initialize();
      return (controller, source);
    } catch (_) {
      // 创建阶段失败时 VideoPlayerController 的 _creatingCompleter 不会完成，
      // 直接 await dispose() 会永久挂起；异步释放即可，不阻塞错误处理。
      unawaited(controller.dispose());
      rethrow;
    }
  }

  /// 串行化画质切换：同一时间只准备/提交一个目标；切换期间的新选择覆盖为
  /// “最后一次有效选择”，不会并发替换控制器或泄漏旧控制器。
  Future<void> _switchSource(StreamSource source) async {
    if (source.url == (_pendingSwitch ?? _source)?.url) return;
    _pendingSwitch = source;
    if (_switchRunning) return;
    _switchRunning = true;
    try {
      while (_pendingSwitch != null) {
        final next = _pendingSwitch!;
        _pendingSwitch = null;
        if (next.url == _source?.url) continue;
        await _performSwitch(next);
      }
    } finally {
      _switchRunning = false;
      if (mounted &&
          _pendingSwitch == null &&
          _loading &&
          (_controller?.value.isInitialized ?? false)) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _performSwitch(StreamSource source) async {
    final old = _controller;
    if (old == null || !old.value.isInitialized) return;

    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    VideoPlayerController? next;
    var oldDetached = false;
    var oldPausedByUs = false;
    var previousWasPlaying = old.value.isPlaying;
    try {
      next = (await _prepare(source)).$1;
      if (!mounted) {
        await next.dispose();
        return;
      }
      // 准备期间用户又选了别的清晰度：丢弃这次结果，不碰旧控制器。
      if (_pendingSwitch != null) {
        await next.dispose();
        return;
      }

      previousWasPlaying = old.value.isPlaying;
      final target = _clampPosition(old.value.position, next.value.duration);

      // 先按旧位置落盘，再摘掉监听：避免新控制器初始化阶段触发假暂停写入 0。
      _saveHistoryNow(force: true);
      old.removeListener(_onPlayerTick);
      oldDetached = true;
      if (old.value.isPlaying) {
        await old.pause();
        oldPausedByUs = true;
      }
      _setKeepAwake(false);

      await next.setPlaybackSpeed(_speed);
      if (target > Duration.zero) {
        await next.seekTo(target);
      }
      if (previousWasPlaying) {
        await next.play();
      } else {
        await next.pause();
      }

      if (!mounted) {
        await next.dispose();
        return;
      }
      if (_pendingSwitch != null) {
        // 提交前出现更新的目标：回滚本次，交给队列继续处理最新选择。
        await next.dispose();
        next = null;
        await _restoreOld(
          old,
          wasPausedByUs: oldPausedByUs,
          wasPlaying: previousWasPlaying,
        );
        oldDetached = false;
        return;
      }

      final committed = next;
      next = null;
      _controller = committed;
      _source = source;
      _wasPlaying = previousWasPlaying;
      committed.addListener(_onPlayerTick);
      if (source.quality > 0) {
        ref
            .read(playbackSettingsProvider.notifier)
            .setPreferredQuality(source.quality);
      }
      setState(() {
        _loading = false;
        _error = null;
      });
      _setKeepAwake(previousWasPlaying);
      _scheduleHide();
      try {
        await old.dispose();
      } catch (error, stack) {
        AppErrorReporter.instance.report(
          error,
          stack,
          category: ErrorCategory.playback,
          context: {
            'stage': 'disposeReplacedController',
            'videoId': widget.videoId,
          },
        );
      }
    } catch (error, stack) {
      if (next != null) {
        try {
          await next.dispose();
        } catch (_) {}
      }
      if (mounted && oldDetached && identical(_controller, old)) {
        await _restoreOld(
          old,
          wasPausedByUs: oldPausedByUs,
          wasPlaying: previousWasPlaying,
        );
      }
      AppErrorReporter.instance.report(
        error,
        stack,
        category: ErrorCategory.playback,
        context: {
          'stage': 'switchSource',
          'videoId': widget.videoId,
          'quality': source.quality,
        },
      );
      if (!mounted) return;
      // 不回滚成整页错误态：保留旧画面与旧控制器，只给一次性提示。
      if (_controller?.value.isInitialized ?? false) {
        _showHint(
          Icons.error_outline_rounded,
          AppStrings.of(context).qualitySwitchFailed,
          duration: const Duration(seconds: 2),
        );
      }
    }
  }

  /// 提交新源前出现更新的选择时，恢复旧控制器原来的播放/暂停状态。
  Future<void> _restoreOld(
    VideoPlayerController old, {
    required bool wasPausedByUs,
    required bool wasPlaying,
  }) async {
    if (!identical(_controller, old)) return;
    old.addListener(_onPlayerTick);
    _wasPlaying = wasPlaying;
    if (wasPausedByUs && wasPlaying) {
      try {
        await old.play();
      } catch (_) {}
      _setKeepAwake(true);
      return;
    }
    _setKeepAwake(old.value.isPlaying);
  }

  /// 超出新源时长时留 0.5 秒余量，避免刚好 seek 到结尾直接触发播放完成。
  static Duration _clampPosition(Duration position, Duration duration) {
    if (position < Duration.zero) return Duration.zero;
    if (duration <= Duration.zero) return position;
    final maxTarget = duration > const Duration(seconds: 1)
        ? duration - const Duration(milliseconds: 500)
        : duration;
    return position > maxTarget ? maxTarget : position;
  }

  StreamSource _pick(List<StreamSource> sources, int? preferredQuality) {
    final quality = pickPreferredQuality(
      sources.map((source) => source.quality),
      preferredQuality,
    );
    if (quality == null) return sources.first;
    for (final source in sources) {
      if (source.quality == quality) return source;
    }
    return sources.first;
  }

  void _toggleControls() {
    if (_locked) return;
    setState(() => _controlsVisible = !_controlsVisible);
    if (_controlsVisible) _scheduleHide();
  }

  /// 全屏锁：锁上后单击不再弹出控件，只保留右上角的解锁按钮。
  void _toggleLock() {
    final next = !_locked;
    _hideTimer?.cancel();
    _clearHint();
    setState(() {
      _locked = next;
      _controlsVisible = !next;
    });
    if (!next) _scheduleHide();
  }

  Future<void> _startVerticalGesture(Offset position, Size size) async {
    if (_locked) return;
    _gestureIsBrightness = position.dx < size.width / 2;
    _gestureReady = false;
    _gestureStartValue = null;
    _verticalStartY = position.dy;
    _verticalHeight = size.height <= 0 ? 1 : size.height;

    final controls = _playbackControls;
    if (controls == null) return;
    final value = _gestureIsBrightness
        ? await controls.brightness()
        : await controls.volume();
    if (!mounted) return;

    _gestureStartValue = (value ?? (_gestureIsBrightness ? 0.8 : 0.5)).clamp(
      0.0,
      1.0,
    );
    _gestureReady = true;
    _showGestureValue(_gestureStartValue!);
  }

  void _updateVerticalGesture(Offset position, Size size) {
    if (_locked || !_gestureReady) return;
    final start = _gestureStartValue;
    final controls = _playbackControls;
    if (start == null || controls == null) return;

    final fraction = (_verticalStartY - position.dy) / _verticalHeight;
    final value = (start + fraction).clamp(0.0, 1.0).toDouble();
    if (_gestureIsBrightness) {
      unawaited(controls.setBrightness(value));
    } else {
      unawaited(controls.setVolume(value));
    }
    _showGestureValue(value);
  }

  void _endVerticalGesture() {
    _gestureReady = false;
    _gestureStartValue = null;
  }

  void _startHorizontalGesture(Offset position, Size size) {
    if (_locked) return;
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    _hideTimer?.cancel();
    _horizontalGestureReady = true;
    _horizontalStartX = position.dx;
    _horizontalStartPosition = controller.value.position;
    setState(() {
      _horizontalDragPosition = _horizontalStartPosition.inMilliseconds
          .toDouble();
    });
  }

  void _updateHorizontalGesture(Offset position, Size size) {
    if (_locked || !_horizontalGestureReady) return;
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;

    final width = size.width <= 0 ? 1.0 : size.width;
    final fraction = (position.dx - _horizontalStartX) / width;
    final delta = Duration(milliseconds: (fraction * 90000).round());
    var target = _horizontalStartPosition + delta;
    if (target < Duration.zero) target = Duration.zero;
    if (target > controller.value.duration) target = controller.value.duration;

    final forward = delta >= Duration.zero;
    _showHint(
      forward ? Icons.fast_forward_rounded : Icons.fast_rewind_rounded,
      '${forward ? '+' : '-'}${delta.inSeconds.abs()}s · '
      '${formatDuration(target)}',
      alignment: forward ? Alignment.centerRight : Alignment.centerLeft,
    );
    setState(() {
      _horizontalDragPosition = target.inMilliseconds.toDouble();
    });
  }

  void _endHorizontalGesture() {
    if (!_horizontalGestureReady) return;
    _horizontalGestureReady = false;
    final target = _horizontalDragPosition;
    if (mounted) {
      setState(() => _horizontalDragPosition = null);
    }
    final controller = _controller;
    if (target != null &&
        controller != null &&
        controller.value.isInitialized) {
      unawaited(controller.seekTo(Duration(milliseconds: target.round())));
    }
    _scheduleHide();
  }

  Future<void> _skipIntro() async {
    final controller = _controller;
    final seconds = ref.read(playbackSettingsProvider).introSkipSeconds;
    if (controller == null || !controller.value.isInitialized || seconds <= 0) {
      return;
    }
    final target = Duration(seconds: seconds);
    if (target >= controller.value.duration) return;
    await controller.seekTo(target);
    if (!mounted) return;
    final strings = AppStrings.of(context);
    _showHint(
      Icons.skip_next_rounded,
      '${strings.introSkippedHint} · ${formatDuration(target)}',
    );
    _scheduleHide();
  }

  Future<void> _skipOutro() async {
    final controller = _controller;
    final seconds = ref.read(playbackSettingsProvider).outroSkipSeconds;
    if (controller == null || !controller.value.isInitialized || seconds <= 0) {
      return;
    }
    final duration = controller.value.duration;
    if (duration <= Duration.zero) return;
    await controller.seekTo(duration);
    await controller.pause();
    _setKeepAwake(false);
    if (!mounted) return;
    final strings = AppStrings.of(context);
    _showHint(Icons.skip_next_rounded, strings.outroSkippedHint);
    setState(() => _controlsVisible = true);
  }

  void _showGestureValue(double value) {
    final percent = (value * 100).round();
    final strings = AppStrings.of(context);
    _showHint(
      _gestureIsBrightness
          ? Icons.brightness_6_rounded
          : Icons.volume_up_rounded,
      '${_gestureIsBrightness ? strings.brightnessGesture : strings.volumeGesture} $percent%',
      alignment: _gestureIsBrightness
          ? Alignment.centerLeft
          : Alignment.centerRight,
    );
  }

  Future<void> _replay() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    await controller.seekTo(Duration.zero);
    await controller.play();
    _setKeepAwake(true);
    if (!mounted) return;
    setState(() => _controlsVisible = true);
    _scheduleHide();
  }

  void _scheduleHide() {
    _hideTimer?.cancel();
    _hideTimer = Timer(const Duration(milliseconds: 3200), () {
      if (!mounted) return;
      final playing = _controller?.value.isPlaying ?? false;
      if (!playing || _dragPosition != null) return;
      setState(() => _controlsVisible = false);
    });
  }

  void _setSpeed(double value) {
    setState(() => _speed = value);
    _controller?.setPlaybackSpeed(value);
    ref.read(playbackSettingsProvider.notifier).setSpeed(value);
    _scheduleHide();
  }

  void _seekBy(Duration delta, {required bool forward}) {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;

    final duration = controller.value.duration;
    var target = controller.value.position + delta;
    if (target < Duration.zero) target = Duration.zero;
    if (target > duration) target = duration;
    controller.seekTo(target);

    _showHint(
      forward ? Icons.fast_forward_rounded : Icons.fast_rewind_rounded,
      '${forward ? '+' : '-'}${delta.inSeconds}s · '
      '${formatDuration(target)}',
      alignment: forward ? Alignment.centerRight : Alignment.centerLeft,
    );
    _scheduleHide();
  }

  void _onDoubleTap() {
    final width = MediaQuery.sizeOf(context).width;
    final forward = (_doubleTapX ?? width / 2) >= width / 2;
    _seekBy(const Duration(seconds: 10), forward: forward);
  }

  void _startHold() {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    _speedBeforeHold = _speed;
    controller.setPlaybackSpeed(2.0);
    _showHint(Icons.fast_forward_rounded, AppStrings.of(context).holdSpeedHint);
  }

  void _endHold() {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    controller.setPlaybackSpeed(_speedBeforeHold);
    _clearHint();
  }

  Future<void> _captureFrame() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    final strings = AppStrings.of(context);
    _showHint(Icons.photo_camera_rounded, strings.screenshotSaving);
    final result = await _frameCapture.captureAndSave(controller);
    if (!mounted) return;
    final (icon, text) = switch (result.status) {
      FrameCaptureStatus.saved => (
        Icons.check_circle_rounded,
        strings.screenshotSaved,
      ),
      FrameCaptureStatus.permissionDenied => (
        Icons.lock_outline_rounded,
        strings.screenshotPermissionDenied,
      ),
      FrameCaptureStatus.unsupported => (
        Icons.block_rounded,
        strings.screenshotUnsupported,
      ),
      FrameCaptureStatus.failed => (
        Icons.error_outline_rounded,
        strings.screenshotFailed,
      ),
    };
    _showHint(icon, text, duration: const Duration(milliseconds: 2000));
    _scheduleHide();
  }

  void _showHint(
    IconData icon,
    String text, {
    Alignment alignment = Alignment.center,
    Duration duration = const Duration(milliseconds: 850),
  }) {
    _hintTimer?.cancel();
    setState(() {
      _hintIcon = icon;
      _hintText = text;
      _hintAlignment = alignment;
    });
    _hintTimer = Timer(duration, () {
      if (mounted) _clearHint();
    });
  }

  void _clearHint() {
    _hintTimer?.cancel();
    if (!mounted || _hintText == null) return;
    setState(() => _hintText = null);
  }

  Future<void> _toggleFullscreen() async {
    final next = !_fullscreen;
    setState(() {
      _fullscreen = next;
      _controlsVisible = true;
      if (!next) _locked = false;
    });
    if (next) {
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
      await SystemChrome.setPreferredOrientations([
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
    } else {
      await SystemChrome.setPreferredOrientations([
        DeviceOrientation.portraitUp,
      ]);
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
    _scheduleHide();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    final initialized = controller != null && controller.value.isInitialized;
    final playback = ref.watch(playbackSettingsProvider);

    return PopScope(
      canPop: !_fullscreen,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && _fullscreen) {
          _toggleFullscreen();
        }
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          fit: StackFit.expand,
          children: [
            PlayerSurface(
              controller: controller,
              error: _error,
              onRetry: () => _load(refresh: true),
              onVerify: _error?.action == HanimeErrorAction.verify
                  ? () async {
                      await ref
                          .read(cloudflareVerifierProvider)
                          .requestVerification();
                      if (mounted) await _load(refresh: true);
                    }
                  : null,
              onViewCached: _error?.action == HanimeErrorAction.cached
                  ? () => context.go('/library')
                  : null,
              onReport: _error?.action == HanimeErrorAction.report
                  ? () {
                      ScaffoldMessenger.of(
                        context,
                      ).showSnackBar(const SnackBar(content: Text('已上报，感谢反馈')));
                    }
                  : null,
            ),
            // 首帧前没有控件层：给用户一个可见的返回入口，避免网络慢时只能等。
            if (!initialized)
              Positioned(
                top: 0,
                left: 0,
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 10, 0, 0),
                    child: PlayerRoundButton(
                      icon: Icons.arrow_back_rounded,
                      onTap: () {
                        _saveHistoryNow(force: true);
                        context.pop();
                      },
                    ),
                  ),
                ),
              ),
            if (initialized)
              PlayerGestureOverlay(
                controller: controller,
                controlsVisible: _controlsVisible,
                title: _detail?.film.title ?? '',
                sources: _sources,
                source: _source,
                speed: _speed,
                fullscreen: _fullscreen,
                onTap: _toggleControls,
                onDoubleTapDown: (position) {
                  _doubleTapX = position.dx;
                },
                onDoubleTap: _onDoubleTap,
                onHoldStart: _startHold,
                onHoldEnd: _endHold,
                onBack: () {
                  _saveHistoryNow(force: true);
                  context.pop();
                },
                onTogglePlay: () {
                  if (controller.value.isPlaying) {
                    controller.pause();
                    _setKeepAwake(false);
                    setState(() => _controlsVisible = true);
                  } else {
                    controller.play();
                    _setKeepAwake(true);
                    _scheduleHide();
                  }
                },
                onReplay: _replay,
                onToggleFullscreen: _toggleFullscreen,
                onSpeedSelected: _setSpeed,
                onDragChanged: (value) {
                  setState(() => _dragPosition = value);
                },
                onDragEnd: (position) {
                  setState(() => _dragPosition = null);
                  controller.seekTo(position);
                  _scheduleHide();
                },
                dragPosition: _dragPosition ?? _horizontalDragPosition,
                onSourceSelected: _switchSource,
                locked: _locked,
                onToggleLock: _toggleLock,
                onVerticalDragStart: _startVerticalGesture,
                onVerticalDragUpdate: _updateVerticalGesture,
                onVerticalDragEnd: _endVerticalGesture,
                onHorizontalDragStart: _startHorizontalGesture,
                onHorizontalDragUpdate: _updateHorizontalGesture,
                onHorizontalDragEnd: _endHorizontalGesture,
                introSkipSeconds: playback.introSkipSeconds,
                outroSkipSeconds: playback.outroSkipSeconds,
                onSkipIntro: playback.introSkipSeconds > 0 ? _skipIntro : null,
                onSkipOutro: playback.outroSkipSeconds > 0 ? _skipOutro : null,
                onScreenshot: _captureFrame,
                hintText: _hintText,
                hintIcon: _hintIcon,
                hintAlignment: _hintAlignment,
              ),
            if (_locked)
              Positioned(
                top: 0,
                right: 0,
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(0, 10, 14, 0),
                    child: PlayerRoundButton(
                      icon: Icons.lock_open_rounded,
                      onTap: _toggleLock,
                    ),
                  ),
                ),
              ),
            if (_loading && controller != null)
              const Positioned.fill(
                child: IgnorePointer(
                  child: Center(
                    child: SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white70,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
