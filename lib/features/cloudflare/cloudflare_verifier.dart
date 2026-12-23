import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../app/navigator_key.dart';
import '../../data/providers/cloudflare_providers.dart';
import '../../data/remote/hanime_selectors.dart';
import 'presentation/cloudflare_verification_page.dart';

/// HTTP 客户端遇到 403 / 挑战页时的回落：弹出 WebView 让用户验证一次，
/// 验证成功后重试原请求。
class CloudflareVerifier {
  CloudflareVerifier(this._ref);

  final Ref _ref;
  Future<bool>? _inFlight;

  /// 同一时间只允许一个验证页；并发失败共享同一个结果。
  Future<bool> requestVerification() {
    final running = _inFlight;
    if (running != null) return running;

    final future = _run().whenComplete(() => _inFlight = null);
    _inFlight = future;
    return future;
  }

  Future<bool> _run() async {
    if (WebViewPlatform.instance == null) return false;
    final navigator = appNavigatorKey.currentState;
    if (navigator == null) return false;

    final notifier = _ref.read(cloudflareSessionProvider.notifier);
    // 现有会话已经被站点拒绝，先判失效，验证成功后再覆盖。
    await notifier.invalidate();

    final result = await navigator.push<bool>(
      MaterialPageRoute<bool>(
        fullscreenDialog: true,
        builder: (context) => CloudflareVerificationPage(
          url: _siteUrl(),
          onVerified: (cookies, userAgent) async {
            await notifier.markVerified(
              cookies: cookies,
              userAgent: userAgent,
            );
            if (navigator.mounted) navigator.pop(true);
          },
          onCancel: () {
            if (navigator.mounted) navigator.pop(false);
          },
        ),
      ),
    );
    return result ?? false;
  }

  String _siteUrl() {
    try {
      return HanimeSelectors.current.baseUrl;
    } on StateError {
      return 'https://hanime1.me';
    }
  }
}

final cloudflareVerifierProvider = Provider<CloudflareVerifier>(
  (ref) => CloudflareVerifier(ref),
);
