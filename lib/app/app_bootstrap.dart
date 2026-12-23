import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/glass/glass_program.dart';
import '../data/providers/cloudflare_providers.dart';
import '../data/providers/hanime_providers.dart';
import '../data/remote/cloudflare_session.dart';
import '../data/remote/hanime_selectors.dart';

/// 冷启动后台初始化：先把首帧交给 `runApp`，再补 shader、站点选择器、
/// Cloudflare 会话与缓存清理。
///
/// 每一步失败都只降级，不阻塞启动；内容页通过等待本 provider 避免在
/// 选择器就绪前发请求（此时展示骨架而不是报错）。
class AppBootstrap extends AsyncNotifier<void> {
  @override
  Future<void> build() async {
    final session = _safe(loadStoredCloudflareSession);

    await Future.wait<void>([
      // 每个平台调用都可能因插件/引擎回调不可用而悬挂（尤其是测试环境），
      // 明确给上限，超时就按降级路径继续启动。
      _safe(() => GlassProgram.preload().timeout(const Duration(seconds: 2))),
      _safe(
        () => HanimeSelectors.preload().timeout(const Duration(seconds: 3)),
      ),
    ]);

    final payload = await session;
    if (payload != null) {
      ref.read(cloudflareSessionProvider.notifier).hydrate(payload);
    }

    await _safe(
      () => ref
          .read(responseCacheProvider)
          .prune()
          .timeout(const Duration(seconds: 3)),
    );
  }

  Future<T?> _safe<T>(Future<T> Function() action) async {
    try {
      return await action();
    } catch (_) {
      return null;
    }
  }
}

final appBootstrapProvider = AsyncNotifierProvider<AppBootstrap, void>(
  AppBootstrap.new,
);
