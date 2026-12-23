import 'package:material_ui/material_ui.dart';

import '../hanime_error_copy.dart';

/// 按错误类型渲染附加操作：去验证 / 先看缓存 / 上报问题。
///
/// 具体动作由页面提供，避免共享层依赖 Cloudflare 验证与路由。
class HanimeErrorActionButton extends StatelessWidget {
  const HanimeErrorActionButton({
    super.key,
    required this.copy,
    this.onVerify,
    this.onViewCached,
    this.onReport,
  });

  final HanimeErrorCopy copy;
  final VoidCallback? onVerify;
  final VoidCallback? onViewCached;
  final VoidCallback? onReport;

  @override
  Widget build(BuildContext context) {
    final action = copy.action;
    if (action == null) return const SizedBox.shrink();

    final onPressed = switch (action) {
      HanimeErrorAction.verify => onVerify,
      HanimeErrorAction.cached => onViewCached,
      HanimeErrorAction.report => onReport,
    };
    if (onPressed == null) return const SizedBox.shrink();

    return TextButton(
      onPressed: onPressed,
      child: Text(hanimeErrorActionLabel(action)),
    );
  }
}
