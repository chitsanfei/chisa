import 'package:chisa/core/player/playback_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('解码线程按核数取值，保留一个核并限制上限', () {
    expect(PlaybackEngine.decoderThreadsFor(1), 1);
    expect(PlaybackEngine.decoderThreadsFor(2), 1);
    expect(PlaybackEngine.decoderThreadsFor(4), 3);
    expect(PlaybackEngine.decoderThreadsFor(6), 4);
    expect(PlaybackEngine.decoderThreadsFor(16), 4);
  });

  test('硬件解码器优先，FFmpeg 多线程与 dav1d 兜底', () {
    expect(PlaybackEngine.decodersFor(isIOS: false, threads: 3), [
      'AMediaCodec',
      'FFmpeg:threads=3',
      'dav1d',
    ]);
    expect(PlaybackEngine.decodersFor(isIOS: true, threads: 4), [
      'VT',
      'FFmpeg:threads=4',
      'dav1d',
    ]);
    // 非法线程数兜底为 1，不生成 threads=0 / 负数。
    expect(PlaybackEngine.decodersFor(isIOS: false, threads: 0), [
      'AMediaCodec',
      'FFmpeg:threads=1',
      'dav1d',
    ]);
  });

  test('FVP 选项只启用单源可验证能力：硬解回退、截帧与 range 缓存', () {
    final options = PlaybackEngine.buildOptions(isIOS: false, threads: 3);
    expect(options['platforms'], ['android', 'ios']);
    // tunnel 必须关闭，否则 Android 直通 Surface 无法 snapshot 读回。
    expect(options['tunnel'], isFalse);
    expect(options['fastSeek'], isFalse);
    expect(options['maxWidth'], 1920);
    expect(options['maxHeight'], 1080);
    expect(options['video.decoders'], [
      'AMediaCodec',
      'FFmpeg:threads=3',
      'dav1d',
    ]);

    final player = options['player']! as Map<String, String>;
    expect(player['video.decoder'], 'threads=3');
    expect(player['demux.buffer.ranges'], '4');
    expect(player['demux.buffer.protocols'], 'http,https,file');
    expect(player['buffer'], '1500+8000');
    // 这是缓存键，不是并发分片下载开关；单源 MP4 不做并行分片请求。
    expect(
      player.keys.where((key) => key.contains('segment') || key.contains('concurrent')),
      isEmpty,
    );
  });
}