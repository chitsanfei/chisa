import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:screen_brightness/screen_brightness.dart';
import 'package:volume_controller/volume_controller.dart';

/// 亮度与音量的可注入边界；测试里替换成内存实现，不碰平台通道。
abstract interface class PlaybackControls {
  Future<double?> brightness();

  Future<void> setBrightness(double value);

  Future<void> resetBrightness();

  Future<double?> volume();

  Future<void> setVolume(double value);
}

class SystemPlaybackControls implements PlaybackControls {
  const SystemPlaybackControls();

  @override
  Future<double?> brightness() async {
    try {
      return await ScreenBrightness.instance.application;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> setBrightness(double value) async {
    try {
      await ScreenBrightness.instance.setApplicationScreenBrightness(
        value.clamp(0.0, 1.0).toDouble(),
      );
    } catch (_) {
      // 平台不支持时忽略，手势提示仍会显示目标值。
    }
  }

  @override
  Future<void> resetBrightness() async {
    try {
      await ScreenBrightness.instance.resetApplicationScreenBrightness();
    } catch (_) {}
  }

  @override
  Future<double?> volume() async {
    try {
      return await VolumeController.instance.getVolume();
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> setVolume(double value) async {
    try {
      await VolumeController.instance.setVolume(
        value.clamp(0.0, 1.0).toDouble(),
      );
    } catch (_) {
      // 同上。
    }
  }
}

final playbackControlsProvider = Provider<PlaybackControls>(
  (ref) => const SystemPlaybackControls(),
);
