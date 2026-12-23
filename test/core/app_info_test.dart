import 'package:chisa/core/app_info/app_info.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('版本信息始终可读，插件缺失时给出占位', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final info = await container.read(appInfoProvider.future);
    expect(info.version, isNotEmpty);
    expect(info.label, isNotEmpty);
  });
}
