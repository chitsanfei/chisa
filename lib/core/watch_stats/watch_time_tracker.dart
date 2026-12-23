/// 从播放器进度采样中累计真实观看时长。
///
/// 只接受相邻两次采样之间正向且不超过 [maxTickGap] 的增量，因此拖动 / 跳转
/// 进度条不会被误计为观看时间；累计满 [flushEvery] 或暂停 / 退出时返回可落盘的秒数。
class WatchTimeTracker {
  WatchTimeTracker({
    this.flushEvery = const Duration(seconds: 5),
    this.maxTickGap = const Duration(seconds: 5),
  });

  final Duration flushEvery;
  final Duration maxTickGap;

  Duration? _lastPosition;
  Duration _pending = Duration.zero;

  /// 输入一次播放器采样；需要落盘时返回整秒数，否则返回 null。
  int? observe({required Duration position, required bool playing}) {
    if (!playing) {
      _lastPosition = null;
      return flush();
    }
    final last = _lastPosition;
    _lastPosition = position;
    if (last == null) return null;
    final delta = position - last;
    if (delta <= Duration.zero || delta > maxTickGap) return null;
    _pending += delta;
    if (_pending < flushEvery) return null;
    return flush();
  }

  /// 立即取出当前累计的整秒数（不足一秒的部分保留到下次）。
  int? flush() {
    final seconds = _pending.inSeconds;
    if (seconds <= 0) return null;
    _pending -= Duration(seconds: seconds);
    return seconds;
  }

  /// 切换视频或重置播放器时调用：丢弃未满一秒的余数与位置基准。
  void reset() {
    _lastPosition = null;
    _pending = Duration.zero;
  }
}
