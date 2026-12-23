import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Cloudflare 会话在安全存储里的 key。换结构时请同时升级 [sessionVersion]。
const String cloudflareSessionStorageKey = 'chisa.cloudflare.session.v1';

/// cf_clearance 的实际有效期由站点决定；这里只做一个保守的本地上限，
/// 过期后重新走一次 WebView 验证。拿到 403 时也会立即判为失效。
const Duration cloudflareSessionTtl = Duration(hours: 3);

/// WebView 里完成验证后拿到的会话：整串 Cookie + WebView 的真实 UA。
///
/// 不伪造 `sec-ch-ua`，HTTP 客户端只发送浏览器会话里真实存在的 UA 和 Cookie。
class CloudflareSessionData {
  const CloudflareSessionData({
    required this.cookies,
    required this.obtainedAt,
    this.userAgent,
  });

  final String cookies;
  final String? userAgent;
  final DateTime obtainedAt;

  bool get hasClearance => cookies
      .split(';')
      .any((part) => part.trim().startsWith('cf_clearance='));

  bool isFresh({
    DateTime? now,
    Duration ttl = cloudflareSessionTtl,
  }) {
    final reference = now ?? DateTime.now();
    final age = reference.difference(obtainedAt);
    return !age.isNegative && age < ttl;
  }

  Map<String, Object?> toJson() {
    return {
      'cookies': cookies,
      'userAgent': userAgent,
      'obtainedAtMs': obtainedAt.millisecondsSinceEpoch,
    };
  }

  static CloudflareSessionData? fromJson(Object? value) {
    if (value is! Map) return null;
    final cookies = value['cookies'];
    final obtainedAtMs = value['obtainedAtMs'];
    if (cookies is! String) return null;
    if (obtainedAtMs is! num) return null;

    final userAgent = value['userAgent'];
    return CloudflareSessionData(
      cookies: cookies,
      userAgent: userAgent is String && userAgent.isNotEmpty ? userAgent : null,
      obtainedAt: DateTime.fromMillisecondsSinceEpoch(obtainedAtMs.toInt()),
    );
  }
}

/// 持久化接口；生产实现用系统安全存储，测试注入内存实现。
abstract interface class CloudflareSessionStore {
  Future<String?> read();

  Future<void> write(String value);

  Future<void> clear();
}

class SecureCloudflareSessionStore implements CloudflareSessionStore {
  const SecureCloudflareSessionStore([
    this._storage = const FlutterSecureStorage(),
  ]);

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read() => _storage.read(key: cloudflareSessionStorageKey);

  @override
  Future<void> write(String value) =>
      _storage.write(key: cloudflareSessionStorageKey, value: value);

  @override
  Future<void> clear() => _storage.delete(key: cloudflareSessionStorageKey);
}

/// 启动时读取一次会话；安全存储不可用或超时就当作没有会话。
Future<CloudflareSessionPayload?> loadStoredCloudflareSession({
  CloudflareSessionStore store = const SecureCloudflareSessionStore(),
  Duration timeout = const Duration(seconds: 2),
}) async {
  try {
    final raw = await store.read().timeout(timeout);
    return CloudflareSessionPayload.decode(raw);
  } catch (_) {
    return null;
  }
}

/// 持久化内容：会话 + 用户是否选择过「稍后验证」。
class CloudflareSessionPayload {
  const CloudflareSessionPayload({this.data, this.skipped = false});

  static const int version = 1;

  final CloudflareSessionData? data;
  final bool skipped;

  String encode() {
    return jsonEncode({
      'version': version,
      'skipped': skipped,
      'data': data?.toJson(),
    });
  }

  static CloudflareSessionPayload? decode(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      final version = (decoded['version'] as num?)?.toInt();
      if (version != CloudflareSessionPayload.version) return null;
      return CloudflareSessionPayload(
        data: CloudflareSessionData.fromJson(decoded['data']),
        skipped: decoded['skipped'] == true,
      );
    } on FormatException {
      return null;
    }
  }
}
