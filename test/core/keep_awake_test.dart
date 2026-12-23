import 'package:chisa/core/platform/keep_awake.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('常亮开关去重并按顺序调用，不触碰平台通道', () async {
    final keepAwake = _FakeKeepAwake();
    final controller = KeepAwakeController(keepAwake);

    await controller.setEnabled(true);
    await controller.setEnabled(true);
    expect(keepAwake.calls, ['enable']);

    await controller.setEnabled(false);
    await controller.setEnabled(false);
    expect(keepAwake.calls, ['enable', 'disable']);

    await controller.setEnabled(true);
    expect(keepAwake.calls, ['enable', 'disable', 'enable']);
  });

  test('平台调用失败不会向上抛', () async {
    final keepAwake = _FakeKeepAwake()..failure = StateError('no plugin');
    final controller = KeepAwakeController(keepAwake);

    await controller.setEnabled(true);
    await controller.setEnabled(false);
    expect(controller.enabled, isFalse);
  });
}

class _FakeKeepAwake implements KeepAwake {
  final List<String> calls = [];
  Object? failure;

  @override
  Future<void> enable() async {
    calls.add('enable');
    if (failure != null) throw failure!;
  }

  @override
  Future<void> disable() async {
    calls.add('disable');
    if (failure != null) throw failure!;
  }
}
