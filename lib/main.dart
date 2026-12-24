import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/chisa_app.dart';
import 'app/error_handling.dart';
import 'core/observability/error_reporter.dart';
import 'core/player/playback_engine.dart';
import 'core/player/third_party_notices.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  registerThirdPartyNotices();
  // Sentry 只在 --dart-define=SENTRY_DSN=... 时启用，DSN 不落仓库。
  await AppErrorReporter.init(appRunner: _boot);
}

Future<void> _boot() async {
  installErrorHandlers();
  // Android / iOS 启用 FVP 硬解 + 多线程软件回退；其它平台保持官方实现。
  PlaybackEngine.register();
  // 先出首帧：shader、站点选择器、Cloudflare 会话与缓存清理都挪到
  // appBootstrapProvider，由骨架屏覆盖这段等待。
  runApp(const ProviderScope(child: ChisaApp()));
}
