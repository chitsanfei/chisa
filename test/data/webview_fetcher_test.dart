import 'dart:convert';

import 'package:chisa/data/remote/webview_fetcher.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('解码 Android 返回的 JSON 文本（引号与 \\u003C 转义）', () {
    final encoded = jsonEncode('<html><body>ok</body></html>');

    expect(
      decodeJavaScriptResult(encoded),
      '<html><body>ok</body></html>',
    );
  });

  test('iOS 直接返回的原始 HTML 原样保留', () {
    const raw = '<html><body>ok</body></html>';

    expect(decodeJavaScriptResult(raw), raw);
  });

  test('非字符串与 JSON null 正常降级', () {
    expect(decodeJavaScriptResult(42), '42');
    expect(decodeJavaScriptResult('null'), '');
  });
}
