import 'package:material_ui/material_ui.dart';

import 'local_error_view.dart';
import 'router.dart';

/// 进程级兜底：构建 / 布局 / 绘制异常落到本地错误页，不再整屏红屏。
void installErrorHandlers() {
  final previousOnError = FlutterError.onError;
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    // Sentry 等上层可能已经装过自己的 handler，保留它继续上报；
    // 默认的 presentError 已经调用过，不重复打印。
    if (previousOnError != null &&
        previousOnError != FlutterError.presentError) {
      previousOnError(details);
    }
  };
  ErrorWidget.builder = (details) => LocalErrorView(
    onBack: () {
      if (appRouter.canPop()) appRouter.pop();
    },
    onHome: () => appRouter.go('/'),
  );
}
