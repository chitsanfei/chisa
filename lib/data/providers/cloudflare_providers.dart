import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../remote/cloudflare_session.dart';

final cloudflareSessionStoreProvider = Provider<CloudflareSessionStore>(
  (ref) => const SecureCloudflareSessionStore(),
);

/// 启动时在 `runApp` 之前读到的会话；测试 / 未初始化时为 null。
final cloudflareInitialSessionProvider = Provider<CloudflareSessionPayload?>(
  (ref) => null,
);

class CloudflareSessionState {
  const CloudflareSessionState({
    this.loading = false,
    this.data,
    this.skipped = false,
  });

  final bool loading;
  final CloudflareSessionData? data;
  final bool skipped;

  bool get ready => data?.isFresh() ?? false;

  String? get cookieHeader {
    final cookies = ready ? data!.cookies : null;
    return cookies == null || cookies.isEmpty ? null : cookies;
  }

  String? get userAgent => ready ? data!.userAgent : null;
}

/// 管理 WebView 验证得到的 Cloudflare 会话。
///
/// 会话写入系统安全存储（Android Keystore / iOS Keychain），过期或 403 后
/// 重新验证；「稍后验证」只影响首次启动的自动拦截，之后仍会在 403 时弹验证。
class CloudflareSessionNotifier extends Notifier<CloudflareSessionState> {
  @override
  CloudflareSessionState build() {
    final initial = ref.read(cloudflareInitialSessionProvider);
    return CloudflareSessionState(
      data: initial?.data,
      skipped: initial?.skipped ?? false,
    );
  }

  CloudflareSessionStore get _store => ref.read(cloudflareSessionStoreProvider);

  /// 冷启动后台读取完成后回填；在此之前 Gate 会等待 bootstrap。
  void hydrate(CloudflareSessionPayload payload) {
    state = CloudflareSessionState(
      data: payload.data,
      skipped: payload.skipped,
    );
  }

  Future<void> markVerified({
    required String cookies,
    String? userAgent,
  }) async {
    final data = CloudflareSessionData(
      cookies: cookies,
      userAgent: userAgent,
      obtainedAt: DateTime.now(),
    );
    state = CloudflareSessionState(data: data);
    await _persist();
  }

  /// 用户选择先跳过首启验证；403 时仍会再次提示。
  Future<void> skip() async {
    state = CloudflareSessionState(data: state.data, skipped: true);
    await _persist();
  }

  /// 403 / 挑战页说明会话已失效，清掉并等待下一次验证。
  Future<void> invalidate() async {
    state = const CloudflareSessionState();
    try {
      await _store.clear();
    } catch (_) {
      // 忽略：内存里已经没有会话。
    }
  }

  Future<void> _persist() async {
    final payload = CloudflareSessionPayload(
      data: state.data,
      skipped: state.skipped,
    );
    try {
      await _store.write(payload.encode()).timeout(
        const Duration(seconds: 2),
      );
    } catch (_) {
      // 写失败不影响本次会话，下次启动重新验证即可。
    }
  }
}

final cloudflareSessionProvider =
    NotifierProvider<CloudflareSessionNotifier, CloudflareSessionState>(
      CloudflareSessionNotifier.new,
    );
