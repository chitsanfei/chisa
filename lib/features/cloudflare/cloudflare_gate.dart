import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../app/app_bootstrap.dart';
import '../../core/theme/app_colors.dart';
import '../../data/providers/cloudflare_providers.dart';
import '../../data/remote/hanime_selectors.dart';
import 'presentation/cloudflare_verification_page.dart';

/// 首次启动时先在 WebView 里建立站点会话。
///
/// 只决定一次：启动时没有可用会话才拦截。之后运行中遇到 403 由
/// [CloudflareVerifier] 以路由方式再次打开，不会把整个导航器换掉。
class CloudflareGate extends ConsumerStatefulWidget {
  const CloudflareGate({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<CloudflareGate> createState() => _CloudflareGateState();
}

class _CloudflareGateState extends ConsumerState<CloudflareGate> {
  bool? _needsFirstVerification;

  @override
  Widget build(BuildContext context) {
    final bootstrap = ref.watch(appBootstrapProvider);
    final session = ref.watch(cloudflareSessionProvider);

    // 会话还在后台读取：让内容页先用骨架占位，不要把验证页闪出来。
    if (bootstrap.isLoading) return widget.child;

    if (session.loading) {
      return ColoredBox(color: context.colors.background);
    }

    _needsFirstVerification ??=
        !session.ready &&
        !session.skipped &&
        WebViewPlatform.instance != null;

    if (_needsFirstVerification == true && (session.ready || session.skipped)) {
      _needsFirstVerification = false;
    }

    if (_needsFirstVerification == true) {
      return CloudflareVerificationPage(
        url: _siteUrl(),
        onVerified: (cookies, userAgent) {
          ref
              .read(cloudflareSessionProvider.notifier)
              .markVerified(cookies: cookies, userAgent: userAgent);
        },
        onCancel: () => ref.read(cloudflareSessionProvider.notifier).skip(),
      );
    }

    return widget.child;
  }

  String _siteUrl() {
    try {
      return HanimeSelectors.current.baseUrl;
    } on StateError {
      return _fallbackBaseUrl;
    }
  }
}

/// 启动时读取本地会话只花几毫秒；这里给验证页一个稳定的兜底地址。
const String _fallbackBaseUrl = 'https://hanime1.me';
