import 'package:chisa/data/remote/hanime_exception.dart';
import 'package:chisa/shared/hanime_error_copy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('六种错误码各自映射到不同文案与动作', () {
    const codes = [
      HanimeErrorCode.blocked,
      HanimeErrorCode.timeout,
      HanimeErrorCode.offline,
      HanimeErrorCode.parse,
      HanimeErrorCode.notFound,
      HanimeErrorCode.sourceExpired,
    ];

    final messages = codes
        .map((code) => hanimeErrorCopy(HanimeException(code)).message)
        .toSet();

    expect(messages, hasLength(codes.length));

    expect(
      hanimeErrorCopy(const HanimeException(HanimeErrorCode.blocked)).action,
      HanimeErrorAction.verify,
    );
    expect(
      hanimeErrorCopy(const HanimeException(HanimeErrorCode.offline)).action,
      HanimeErrorAction.cached,
    );
    expect(
      hanimeErrorCopy(const HanimeException(HanimeErrorCode.parse)).action,
      HanimeErrorAction.report,
    );
  });

  test('未知异常使用调用方给的兜底文案', () {
    final copy = hanimeErrorCopy(StateError('boom'), fallback: '自定义兜底');
    expect(copy.message, '自定义兜底');
    expect(copy.action, isNull);
  });
}
