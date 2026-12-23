import 'package:chisa/data/providers/cloudflare_providers.dart';
import 'package:chisa/data/remote/cloudflare_session.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CloudflareSessionData', () {
    test('识别 cf_clearance 并按 TTL 判断是否过期', () {
      final now = DateTime(2026, 12, 11, 12);
      final data = CloudflareSessionData(
        cookies: '__cf_bm=abc; cf_clearance=xyz',
        userAgent: 'WebView UA',
        obtainedAt: now,
      );

      expect(data.hasClearance, isTrue);
      expect(data.isFresh(now: now.add(const Duration(hours: 1))), isTrue);
      expect(data.isFresh(now: now.add(cloudflareSessionTtl)), isFalse);
    });

    test('JSON 往返保留 Cookie、UA 与时间', () {
      final data = CloudflareSessionData(
        cookies: 'cf_clearance=xyz',
        userAgent: 'WebView UA',
        obtainedAt: DateTime.fromMillisecondsSinceEpoch(1765400000000),
      );

      final restored = CloudflareSessionData.fromJson(data.toJson());
      expect(restored, isNotNull);
      expect(restored!.cookies, data.cookies);
      expect(restored.userAgent, data.userAgent);
      expect(restored.obtainedAt, data.obtainedAt);
    });

    test('payload 拒绝未知版本与坏 JSON', () {
      final payload = CloudflareSessionPayload(
        data: CloudflareSessionData(
          cookies: 'cf_clearance=xyz',
          obtainedAt: DateTime(2026, 12, 11),
        ),
        skipped: true,
      );

      final restored = CloudflareSessionPayload.decode(payload.encode());
      expect(restored?.skipped, isTrue);
      expect(restored?.data?.cookies, 'cf_clearance=xyz');

      expect(CloudflareSessionPayload.decode('not json'), isNull);
      expect(
        CloudflareSessionPayload.decode('{"version":99,"data":null}'),
        isNull,
      );
    });
  });

  group('CloudflareSessionNotifier', () {
    test('验证成功后状态可用并写入存储', () async {
      final store = _MemorySessionStore();
      final container = ProviderContainer(
        overrides: [cloudflareSessionStoreProvider.overrideWithValue(store)],
      );
      addTearDown(container.dispose);

      await container
          .read(cloudflareSessionProvider.notifier)
          .markVerified(cookies: 'cf_clearance=abc', userAgent: 'WebView UA');

      final state = container.read(cloudflareSessionProvider);
      expect(state.ready, isTrue);
      expect(state.cookieHeader, 'cf_clearance=abc');
      expect(state.userAgent, 'WebView UA');

      final persisted = CloudflareSessionPayload.decode(store.value);
      expect(persisted?.data?.cookies, 'cf_clearance=abc');
      expect(persisted?.skipped, isFalse);
    });

    test('稍后验证会被持久化，失效时清空会话', () async {
      final store = _MemorySessionStore();
      final container = ProviderContainer(
        overrides: [cloudflareSessionStoreProvider.overrideWithValue(store)],
      );
      addTearDown(container.dispose);

      final notifier = container.read(cloudflareSessionProvider.notifier);
      await notifier.skip();
      expect(container.read(cloudflareSessionProvider).skipped, isTrue);
      expect(CloudflareSessionPayload.decode(store.value)?.skipped, isTrue);

      await notifier.invalidate();
      expect(container.read(cloudflareSessionProvider).data, isNull);
      expect(store.value, isNull);
    });
  });
}

class _MemorySessionStore implements CloudflareSessionStore {
  String? value;

  @override
  Future<String?> read() async => value;

  @override
  Future<void> write(String value) async => this.value = value;

  @override
  Future<void> clear() async => value = null;
}
