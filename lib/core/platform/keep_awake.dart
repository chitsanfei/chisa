import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

/// 屏幕常亮的可注入边界：测试里替换成内存实现，不触碰平台通道。
abstract interface class KeepAwake {
  Future<void> enable();

  Future<void> disable();
}

class WakelockKeepAwake implements KeepAwake {
  const WakelockKeepAwake();

  @override
  Future<void> enable() async {
    try {
      await WakelockPlus.enable();
    } catch (_) {
      // 桌面/测试环境可能没有实现，常亮失败不应影响播放。
    }
  }

  @override
  Future<void> disable() async {
    try {
      await WakelockPlus.disable();
    } catch (_) {
      // 同上。
    }
  }
}

final keepAwakeProvider = Provider<KeepAwake>(
  (ref) => const WakelockKeepAwake(),
);

/// 串行化开关调用并去重，避免快速暂停/恢复时平台调用乱序。
class KeepAwakeController {
  KeepAwakeController(this._keepAwake);

  final KeepAwake _keepAwake;
  bool _enabled = false;
  Future<void> _tail = Future<void>.value();

  bool get enabled => _enabled;

  Future<void> setEnabled(bool value) {
    if (_enabled == value) return _tail;
    _enabled = value;
    _tail = _tail
        .then((_) => value ? _keepAwake.enable() : _keepAwake.disable())
        .catchError((_) {});
    return _tail;
  }
}
