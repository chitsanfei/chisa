import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// 用真实 WebView 打开站点首页，让 Cloudflare 的 JS / 人机验证自然通过。
///
/// 不注入脚本、不伪造请求：验证通过后把 WebView 里的 Cookie 与 UA 交给
/// 调用方，之后的 HTTP 请求复用同一份浏览器会话。
class CloudflareVerificationPage extends StatefulWidget {
  const CloudflareVerificationPage({
    super.key,
    required this.url,
    required this.onVerified,
    required this.onCancel,
  });

  final String url;
  final void Function(String cookies, String? userAgent) onVerified;
  final VoidCallback onCancel;

  @override
  State<CloudflareVerificationPage> createState() =>
      _CloudflareVerificationPageState();
}

class _CloudflareVerificationPageState
    extends State<CloudflareVerificationPage> {
  late final WebViewController _controller;
  Timer? _poll;
  bool _reported = false;
  bool _checking = false;
  bool _loaded = false;
  String? _error;
  String? _hint;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFF0B0A0E))
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (_) {
            _loaded = true;
            _check();
          },
          onWebResourceError: (error) {
            if (error.isForMainFrame == true && mounted) {
              setState(() => _error = error.description);
            }
          },
        ),
      )
      ..loadRequest(Uri.parse(widget.url));

    // 人机验证通过后不一定发生页面跳转，轮询 Cookie 才能及时继续。
    _poll = Timer.periodic(
      const Duration(milliseconds: 1200),
      (_) => _check(),
    );
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _check({bool force = false}) async {
    if (_reported || _checking) return;
    _checking = true;
    try {
      final uri = Uri.parse(widget.url);
      final cookies = await WebViewCookieManager().getCookies(domain: uri);
      final header = cookies
          .map((cookie) => '${cookie.name}=${cookie.value}')
          .join('; ');
      final hasClearance = cookies.any(
        (cookie) => cookie.name == 'cf_clearance',
      );

      String? title;
      try {
        title = await _controller.getTitle();
      } catch (_) {
        // 页面还没准备好时读标题可能失败，按「未知」处理。
      }
      final challenged = _isChallengeTitle(title);

      // 站点不一定下发 Cookie：页面成功加载且不在挑战页时，至少把
      // WebView 的真实 UA 交给 HTTP 客户端，统一指纹。
      final canProceed = hasClearance || (_loaded && !challenged);

      if (!canProceed) {
        if (force && mounted) {
          setState(() {
            _hint = _loaded
                ? '站点仍在验证中，请稍等片刻再点继续'
                : '页面还没有加载完成，请稍等片刻';
          });
        }
        return;
      }

      String? userAgent;
      try {
        userAgent = await _controller.getUserAgent();
      } catch (_) {
        // UA 拿不到时退回客户端默认 UA。
      }

      _reported = true;
      _poll?.cancel();
      widget.onVerified(header, userAgent);
    } finally {
      _checking = false;
    }
  }

  bool _isChallengeTitle(String? title) {
    if (title == null) return false;
    final lower = title.toLowerCase();
    return lower.contains('just a moment') ||
        lower.contains('attention required') ||
        lower.contains('cloudflare');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0B0A0E),
      body: SafeArea(
        child: Column(
          children: [
            _Header(
              onCancel: widget.onCancel,
              onReload: () {
                setState(() => _error = null);
                _controller.reload();
              },
            ),
            if (_error != null)
              Container(
                width: double.infinity,
                color: const Color(0xFF3A1418),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Text(
                  '页面加载失败：$_error',
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: Color(0xFFFFC9CE),
                  ),
                ),
              ),
            Expanded(child: WebViewWidget(controller: _controller)),
            _Footer(
              hint: _hint,
              onContinue: () => _check(force: true),
              onSkip: widget.onCancel,
            ),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.onCancel, required this.onReload});

  final VoidCallback onCancel;
  final VoidCallback onReload;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 6, 6, 4),
      child: Row(
        children: [
          IconButton(
            onPressed: onCancel,
            icon: const Icon(Icons.close_rounded, color: Colors.white70),
          ),
          const Expanded(
            child: Text(
              '连接站点',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
          IconButton(
            onPressed: onReload,
            icon: const Icon(Icons.refresh_rounded, color: Colors.white70),
          ),
        ],
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer({
    required this.hint,
    required this.onContinue,
    required this.onSkip,
  });

  final String? hint;
  final VoidCallback onContinue;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 10),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: Color(0x22FFFFFF))),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            hint ??
                '首次连接需要在应用内完成一次 Cloudflare 验证。'
                    '验证通过后会自动继续；会话过期时会再次提示。',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11.5,
              height: 1.55,
              color: hint == null ? Colors.white60 : const Color(0xFFFFC9CE),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            height: 44,
            child: FilledButton(
              onPressed: onContinue,
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFE84A78),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: const Text('已完成验证，继续'),
            ),
          ),
          TextButton(
            onPressed: onSkip,
            child: const Text(
              '稍后再说',
              style: TextStyle(fontSize: 12, color: Colors.white54),
            ),
          ),
        ],
      ),
    );
  }
}
