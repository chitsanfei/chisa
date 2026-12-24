import 'dart:io';

import 'package:fvp/fvp.dart' as fvp;
import 'package:video_player/video_player.dart';

/// Android / iOS 上的加速播放配置（FVP / libmdk）。
///
/// 只做三件事：
/// 1. 在移动端把官方 video_player 的默认实现换成 FVP；
/// 2. 给硬件解码器（AMediaCodec / VideoToolbox）之后接多线程软件解码
///    （FFmpeg `threads=N`、dav1d）作为安全回退；
/// 3. 打开 demux packet range cache，减少拖动时对同一字节区间的重复拉取。
///
/// 边界说明：`demux.buffer.ranges` 是**缓存**，不是并行分片下载。站点的源模型
/// 是单条 MP4 直链（没有 HLS/DASH 分片清单），所以本版本不启用到多个 URL /
/// 分片的并发请求；并发只发生在解码侧（硬解器自身的编解码线程、FFmpeg 的
/// `threads=N` frame/slice 多线程、dav1d 线程）。有分片清单的源再评估并发抓取，
/// 不能在单源 MP4 上伪造「分片并发」。
///
/// 非移动端、初始化失败或单元测试里保持官方实现，不改动既有播放链路。
class PlaybackEngine {
  PlaybackEngine._();

  /// 解码线程上限：中低端机也不至于因为线程过多抢 CPU / 内存。
  static const int maxDecoderThreads = 4;

  static bool _registered = false;
  static int _decoderThreads = 1;

  static bool get isRegistered => _registered;
  static int get decoderThreads => _decoderThreads;

  /// 按 CPU 核数取解码线程：保留一个核给 UI / 网络，上限 [maxDecoderThreads]。
  static int decoderThreadsFor(int cores) {
    if (cores <= 2) return 1;
    final threads = cores - 1;
    return threads > maxDecoderThreads ? maxDecoderThreads : threads;
  }

  /// 硬件优先、软件兜底的解码器列表。
  ///
  /// libmdk 按顺序尝试：硬件解码器不可用或打开失败时自动换下一个；
  /// FFmpeg 以 `threads=N` 做多线程软件解码，dav1d 兜底 AV1。
  static List<String> decodersFor({required bool isIOS, required int threads}) {
    final safeThreads = threads < 1 ? 1 : threads;
    final hardware = isIOS ? 'VT' : 'AMediaCodec';
    return [hardware, 'FFmpeg:threads=$safeThreads', 'dav1d'];
  }

  /// 传给 `fvp.registerWith(options: ...)` 的配置。
  ///
  /// - `tunnel: false`：Android 不走直通 Surface，保留截图读回能力；
  /// - `fastSeek: false`：切画质/续播按精确位置恢复；
  /// - `maxWidth/maxHeight`：限制 1080p 纹理，降低高码率 4K 源 OOM 风险；
  /// - `player.demux.buffer.ranges = 4`：libmdk 的 packet range 缓存上限（仅缓存，
  ///   不做并行请求）；`buffer=1500+8000` 控制 1.5s 起播 / 8s 缓冲上限；
  /// - `video.decoders`：硬件解码器 → FFmpeg(`threads=N`) → dav1d，任一级失败
  ///   由 libmdk 按列表顺序回退。
  static Map<String, Object> buildOptions({
    required bool isIOS,
    required int threads,
  }) {
    final safeThreads = threads < 1 ? 1 : threads;
    return {
      'platforms': ['android', 'ios'],
      'fastSeek': false,
      'tunnel': false,
      'maxWidth': 1920,
      'maxHeight': 1080,
      'video.decoders': decodersFor(isIOS: isIOS, threads: safeThreads),
      'player': <String, String>{
        'video.decoder': 'threads=$safeThreads',
        'demux.buffer.ranges': '4',
        'demux.buffer.protocols': 'http,https,file',
        'buffer': '1500+8000',
      },
    };
  }

  /// 在 `runApp` 前调用。
  ///
  /// 无论平台都调用 `fvp.registerWith`，通过 `platforms: ['android', 'ios']`
  /// 让桌面端恢复官方实现（fvp 的 dartPluginClass 会在 main 之前自动注册，
  /// 不能在桌面端直接 return，否则桌面会停留在 FVP 默认实例）。
  static void register() {
    if (_registered) return;
    try {
      final mobile = Platform.isAndroid || Platform.isIOS;
      final threads = decoderThreadsFor(Platform.numberOfProcessors);
      final options = buildOptions(isIOS: Platform.isIOS, threads: threads);
      fvp.registerWith(options: options);
      _decoderThreads = threads;
      _registered = mobile;
    } catch (_) {
      // 插件不可用（例如精简构建或测试环境）时保留官方实现。
      _registered = false;
    }
  }

  /// 当前控制器是否由 FVP 驱动（仅移动端且已成功注册）；测试/桌面返回 false。
  static bool isAccelerated(VideoPlayerController controller) {
    return _registered && controller.dataSource.isNotEmpty;
  }
}
