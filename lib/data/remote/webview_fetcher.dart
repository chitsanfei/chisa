import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// 用真实 WebView 的浏览器网络栈取页面。
///
/// Cloudflare 会拦截非浏览器指纹的 HTTP 客户端；Cookie 注入不够时，
/// 直接把同一 URL 交给 WebView 渲染，再从 DOM 取回内容。仍然是在真实
/// 浏览器内核里完成验证与请求，不绕过挑战、不伪造指纹。
abstract interface class WebPageFetcher {
  Future<String?> fetch(Uri uri, {required bool ajax});
}

/// Android 的 `runJavaScriptReturningResult` 返回 JSON 文本：字符串结果会带
/// 引号并把 `<` 转义成 `<`。iOS 则直接返回字符串，解析失败时按原样使用。
String decodeJavaScriptResult(Object value) {
  if (value is! String) return value.toString();
  try {
    final decoded = jsonDecode(value);
    if (decoded is String) return decoded;
    if (decoded == null) return '';
    return decoded.toString();
  } on FormatException {
    return value;
  }
}

class WebViewFetchBridge implements WebPageFetcher {
  WebViewController? _controller;
  _Job? _active;
  final List<_Job> _queue = [];

  void attach(WebViewController controller) {
    _controller = controller;
    _pump();
  }

  void detach() {
    _controller = null;
    _finish(null);
  }

  @override
  Future<String?> fetch(Uri uri, {required bool ajax}) {
    if (_controller == null) return Future<String?>.value();
    final job = _Job(uri: uri, ajax: ajax);
    _queue.add(job);
    _pump();
    return job.completer.future;
  }

  void onPageFinished() {
    final job = _active;
    final controller = _controller;
    if (job == null || controller == null) return;

    final script = job.ajax
        ? 'document.body ? document.body.innerText : ""'
        : 'document.documentElement ? document.documentElement.outerHTML : ""';

    controller
        .runJavaScriptReturningResult(script)
        .then((value) {
          final text = decodeJavaScriptResult(value);
          if (text.trim().isEmpty) {
            _finish(null);
          } else {
            _finish(text);
          }
        })
        .catchError((_) {
          _finish(null);
        });
  }

  void onError() => _finish(null);

  void _pump() {
    if (_active != null || _queue.isEmpty || _controller == null) return;
    final job = _queue.removeAt(0);
    _active = job;
    job.timer = Timer(const Duration(seconds: 35), () => _finish(null));
    _controller!.loadRequest(job.uri);
  }

  void _finish(String? value) {
    final job = _active;
    if (job == null) return;
    job.timer?.cancel();
    _active = null;
    if (!job.completer.isCompleted) job.completer.complete(value);
    scheduleMicrotask(_pump);
  }
}

class _Job {
  _Job({required this.uri, required this.ajax});

  final Uri uri;
  final bool ajax;
  final Completer<String?> completer = Completer<String?>();
  Timer? timer;
}

/// 挂在应用根部的一个 2×2 WebView，用来执行页面级请求。
class WebViewFetchHost extends StatefulWidget {
  const WebViewFetchHost({
    super.key,
    required this.bridge,
    required this.child,
  });

  final WebViewFetchBridge bridge;
  final Widget child;

  @override
  State<WebViewFetchHost> createState() => _WebViewFetchHostState();
}

class _WebViewFetchHostState extends State<WebViewFetchHost> {
  late final WebViewController _controller;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFF0B0A0E))
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (_) => widget.bridge.onPageFinished(),
          onWebResourceError: (error) {
            if (error.isForMainFrame == true) widget.bridge.onError();
          },
        ),
      );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    widget.bridge.attach(_controller);
  }

  @override
  void dispose() {
    widget.bridge.detach();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        // 不可见但真实挂载的浏览器实例；平台视图必须参与布局才会加载。
        Positioned(
          left: -4,
          top: -4,
          width: 2,
          height: 2,
          child: IgnorePointer(child: WebViewWidget(controller: _controller)),
        ),
      ],
    );
  }
}
