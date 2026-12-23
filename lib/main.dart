import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/chisa_app.dart';
import 'app/error_handling.dart';
import 'core/observability/error_reporter.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Sentry 只在 --dart-define=SENTRY_DSN=... 时启用，DSN 不落仓库。
  await AppErrorReporter.init(appRunner: _boot);
}

Future<void> _boot() async {
  installErrorHandlers();
  // 先出首帧：shader、站点选择器、Cloudflare 会话与缓存清理都挪到
  // appBootstrapProvider，由骨架屏覆盖这段等待。
  runApp(const ProviderScope(child: ChisaApp()));
}
