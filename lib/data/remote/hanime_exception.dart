/// 数据层错误的稳定分类。
///
/// 界面按 [HanimeException.code] 映射文案与操作，不再依赖异常里的中文字符串；
/// [HanimeException.params] 只放定位问题所需的最小上下文（状态码、阶段等）。
enum HanimeErrorCode {
  /// Cloudflare 挑战 / 明确的访问拦截。
  blocked,

  /// 连接或响应超时。
  timeout,

  /// 无网络 / 连接失败。
  offline,

  /// 页面结构变化、关键节点缺失或返回空内容。
  parse,

  /// 资源不存在（例如 404）。
  notFound,

  /// 播放直链过期或没有可用直链。
  sourceExpired,

  /// 未分类错误，展示层使用兜底文案。
  unknown,
}

class HanimeException implements Exception {
  const HanimeException(this.code, {this.params = const {}, this.cause});

  final HanimeErrorCode code;
  final Map<String, Object?> params;
  final Object? cause;

  @override
  String toString() {
    final suffix = params.isEmpty ? '' : ', $params';
    return 'HanimeException(${code.name}$suffix)';
  }
}
