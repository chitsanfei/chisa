import '../data/remote/hanime_exception.dart';

/// 错误态可以提供的附加操作。
enum HanimeErrorAction { verify, cached, report }

/// 展示层错误文案：数据层只给 code，这里映射成用户能看懂的话。
class HanimeErrorCopy {
  const HanimeErrorCopy({
    required this.message,
    this.hint,
    this.action,
  });

  final String message;
  final String? hint;
  final HanimeErrorAction? action;
}

HanimeErrorCopy hanimeErrorCopy(
  Object error, {
  String fallback = '加载失败，请检查网络后重试',
}) {
  final code = error is HanimeException
      ? error.code
      : HanimeErrorCode.unknown;

  return switch (code) {
    HanimeErrorCode.blocked => const HanimeErrorCopy(
      message: '需要完成站点验证',
      hint: 'Cloudflare 要求先确认本次访问；验证完成后会自动重试。',
      action: HanimeErrorAction.verify,
    ),
    HanimeErrorCode.timeout => const HanimeErrorCopy(
      message: '请求超时',
      hint: '网络较慢或站点响应过久，请稍后重试。',
    ),
    HanimeErrorCode.offline => const HanimeErrorCopy(
      message: '网络连接失败',
      hint: '可以先去收藏或历史查看已保存在本机的内容。',
      action: HanimeErrorAction.cached,
    ),
    HanimeErrorCode.parse => const HanimeErrorCopy(
      message: '页面结构发生变化，暂时无法解析',
      hint: '站点可能改版，问题已上报；稍后可重试。',
      action: HanimeErrorAction.report,
    ),
    HanimeErrorCode.notFound => const HanimeErrorCopy(
      message: '没有找到这部影片',
      hint: '链接可能已失效，或影片已被移除。',
    ),
    HanimeErrorCode.sourceExpired => const HanimeErrorCopy(
      message: '播放地址已过期',
      hint: '重新获取一次播放地址即可继续。',
    ),
    HanimeErrorCode.unknown => HanimeErrorCopy(message: fallback),
  };
}

String hanimeErrorActionLabel(HanimeErrorAction action) {
  return switch (action) {
    HanimeErrorAction.verify => '去验证',
    HanimeErrorAction.cached => '先看缓存',
    HanimeErrorAction.report => '上报问题',
  };
}
