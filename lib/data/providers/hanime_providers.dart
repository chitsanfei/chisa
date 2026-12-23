import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/repositories/comment_repository.dart';
import '../../domain/repositories/detail_repository.dart';
import '../../domain/repositories/search_repository.dart';
import '../../features/cloudflare/cloudflare_verifier.dart';
import '../cache/response_cache.dart';
import '../remote/hanime_client.dart';
import '../remote/hanime_parser.dart';
import '../remote/hanime_selectors.dart';
import '../repositories/hanime_comment_repository.dart';
import '../repositories/hanime_detail_repository.dart';
import '../repositories/hanime_search_repository.dart';
import '../remote/webview_fetcher.dart';
import 'cloudflare_providers.dart';

/// 应用根部挂载的 WebView 取页桥；HTTP 被 Cloudflare 拦截时回落到它。
final webViewFetchBridgeProvider = Provider<WebViewFetchBridge>(
  (ref) => WebViewFetchBridge(),
);

/// main() 里先 `HanimeSelectors.preload()`，这里再取。
final hanimeSelectorsProvider = Provider<HanimeSelectors>(
  (ref) => HanimeSelectors.current,
);

final hanimeTransportProvider = Provider<HanimeTransport>((ref) {
  final selectors = ref.watch(hanimeSelectorsProvider);
  return HanimeClient(
    baseUrl: selectors.baseUrl,
    // 会话来自 WebView 验证；没有会话时回退到内置 UA、不带 Cookie。
    cookieProvider: () => ref.read(cloudflareSessionProvider).cookieHeader,
    userAgentProvider: () => ref.read(cloudflareSessionProvider).userAgent,
    // 403 / 挑战页：弹出 WebView 验证，成功后由客户端重试一次。
    onBlocked: () =>
        ref.read(cloudflareVerifierProvider).requestVerification(),
    webFetcher: ref.read(webViewFetchBridgeProvider),
  );
});

final hanimeParserProvider = Provider<HanimeParser>(
  (ref) => HanimeParser(ref.watch(hanimeSelectorsProvider)),
);

/// 全 App 共用一个缓存，保证同一 key 的并发请求合并。
final responseCacheProvider = Provider<ResponseCache>((ref) => ResponseCache());

final searchRepositoryProvider = Provider<SearchRepository>((ref) {
  return HanimeSearchRepository(
    transport: ref.watch(hanimeTransportProvider),
    parser: ref.watch(hanimeParserProvider),
    cache: ref.watch(responseCacheProvider),
  );
});

final detailRepositoryProvider = Provider<DetailRepository>((ref) {
  return HanimeDetailRepository(
    transport: ref.watch(hanimeTransportProvider),
    parser: ref.watch(hanimeParserProvider),
    cache: ref.watch(responseCacheProvider),
  );
});

final commentRepositoryProvider = Provider<CommentRepository>((ref) {
  return HanimeCommentRepository(
    transport: ref.watch(hanimeTransportProvider),
    parser: ref.watch(hanimeParserProvider),
    cache: ref.watch(responseCacheProvider),
  );
});
