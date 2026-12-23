import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers/storage_providers.dart';

/// 播放偏好：默认画质、倍速与片头 / 片尾跳过秒数，均持久化到本机。
class PlaybackSettings {
  const PlaybackSettings({
    this.preferredQuality,
    this.speed = 1.0,
    this.introSkipSeconds = 0,
    this.outroSkipSeconds = 0,
  });

  /// 期望的清晰度（如 1080）。null 表示自动（优先 720 及以下最高档）。
  final int? preferredQuality;

  final double speed;

  /// 播放开始后仍处于该秒数内时，显示「跳過片頭」；0 表示关闭。
  final int introSkipSeconds;

  /// 离结尾不足该秒数时，显示「跳過片尾」；0 表示关闭。
  final int outroSkipSeconds;

  static const double minSpeed = 0.5;
  static const double maxSpeed = 2.0;
  static const int maxSkipSeconds = 120;

  PlaybackSettings copyWith({
    int? preferredQuality,
    bool clearPreferredQuality = false,
    double? speed,
    int? introSkipSeconds,
    int? outroSkipSeconds,
  }) {
    return PlaybackSettings(
      preferredQuality: clearPreferredQuality
          ? null
          : (preferredQuality ?? this.preferredQuality),
      speed: speed ?? this.speed,
      introSkipSeconds: _clampSkip(introSkipSeconds ?? this.introSkipSeconds),
      outroSkipSeconds: _clampSkip(outroSkipSeconds ?? this.outroSkipSeconds),
    );
  }

  Map<String, Object?> toJson() => {
    'preferredQuality': preferredQuality,
    'speed': speed,
    'introSkipSeconds': introSkipSeconds,
    'outroSkipSeconds': outroSkipSeconds,
  };

  static PlaybackSettings? fromJson(Object? value) {
    if (value is! Map) return null;
    final quality = value['preferredQuality'];
    final speed = value['speed'];
    if (quality != null && quality is! num) return null;
    if (speed != null && speed is! num) return null;
    final speedValue = (speed as num?)?.toDouble() ?? 1.0;
    if (speedValue < minSpeed || speedValue > maxSpeed) return null;
    return PlaybackSettings(
      preferredQuality: quality == null ? null : (quality as num).toInt(),
      speed: speedValue,
      introSkipSeconds: _skipFromJson(value['introSkipSeconds']),
      outroSkipSeconds: _skipFromJson(value['outroSkipSeconds']),
    );
  }

  static int _skipFromJson(Object? value) {
    if (value is! num) return 0;
    return _clampSkip(value.toInt());
  }

  static int _clampSkip(int value) => value.clamp(0, maxSkipSeconds).toInt();
}

class PlaybackSettingsNotifier extends Notifier<PlaybackSettings> {
  static const _key = 'chisa.playbackSettings.v1';

  @override
  PlaybackSettings build() {
    _restore();
    return const PlaybackSettings();
  }

  Future<void> _restore() async {
    try {
      final raw = await ref.read(keyValueStoreProvider).read(_key);
      if (raw == null || raw.isEmpty) return;
      final restored = PlaybackSettings.fromJson(jsonDecode(raw));
      if (restored != null) state = restored;
    } catch (_) {
      // 坏数据或读取失败都保持默认设置。
    }
  }

  void setPreferredQuality(int? quality) {
    state = state.copyWith(
      preferredQuality: quality,
      clearPreferredQuality: quality == null,
    );
    _persist();
  }

  void setSpeed(double speed) {
    state = state.copyWith(speed: speed.clamp(0.5, 2.0).toDouble());
    _persist();
  }

  void setIntroSkipSeconds(int seconds) {
    state = state.copyWith(introSkipSeconds: seconds);
    _persist();
  }

  void setOutroSkipSeconds(int seconds) {
    state = state.copyWith(outroSkipSeconds: seconds);
    _persist();
  }

  void _persist() {
    try {
      ref
          .read(keyValueStoreProvider)
          .write(_key, jsonEncode(state.toJson()))
          .catchError((_) {});
    } catch (_) {
      // 写盘失败只影响下次启动。
    }
  }
}

final playbackSettingsProvider =
    NotifierProvider<PlaybackSettingsNotifier, PlaybackSettings>(
      PlaybackSettingsNotifier.new,
    );

/// 从候选画质中挑一个：优先用户设定（缺失时取最接近且不高于设定值的一档），
/// 自动档保持原来的“720 及以下最高”策略。
int? pickPreferredQuality(Iterable<int> qualities, int? preferred) {
  final valid = qualities.where((quality) => quality > 0).toList();
  if (valid.isEmpty) return null;

  if (preferred == null) {
    final capped = valid.where((quality) => quality <= 720).toList()
      ..sort((a, b) => b.compareTo(a));
    if (capped.isNotEmpty) return capped.first;
    valid.sort();
    return valid.first;
  }

  if (valid.contains(preferred)) return preferred;
  final notHigher = valid.where((quality) => quality <= preferred).toList()
    ..sort((a, b) => b.compareTo(a));
  if (notHigher.isNotEmpty) return notHigher.first;
  valid.sort();
  return valid.first;
}
