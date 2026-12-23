import 'dart:async';
import 'dart:typed_data';

import 'package:chisa/data/remote/hanime_client.dart';
import 'package:chisa/data/remote/hanime_exception.dart';
import 'package:chisa/data/remote/webview_fetcher.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('请求卡住时按总时长超时，不会无限等待', () async {
    final adapter = _HangingAdapter();
    final dio = Dio()..httpClientAdapter = adapter;
    final client = HanimeClient(
      baseUrl: 'https://example.com',
      dio: dio,
      minRequestInterval: Duration.zero,
      attemptTimeout: const Duration(milliseconds: 20),
      maxAttempts: 2,
    );

    final stopwatch = Stopwatch()..start();
    await expectLater(
      client.get('/'),
      throwsA(
        isA<HanimeException>().having(
          (error) => error.code,
          'code',
          HanimeErrorCode.timeout,
        ),
      ),
    );

    expect(adapter.requests, 2);
    expect(stopwatch.elapsed, lessThan(const Duration(seconds: 5)));
  });

  test('使用 WebView 会话的 UA 与 Cookie，且不伪造 sec-ch-ua', () async {
    final adapter = _StubAdapter([
      (_) => _response('<html>ok</html>'),
    ]);
    final client = _client(
      adapter,
      cookieProvider: () => 'cf_clearance=abc; __cf_bm=def',
      userAgentProvider: () => 'WebView UA',
    );

    expect(await client.get('/'), '<html>ok</html>');

    final headers = adapter.requests.single.headers;
    expect(headers['User-Agent'], 'WebView UA');
    expect(headers['Cookie'], 'cf_clearance=abc; __cf_bm=def');
    expect(headers.containsKey('sec-ch-ua'), isFalse);
  });

  test('403 后弹验证并重试一次原请求', () async {
    final adapter = _StubAdapter([
      (_) => _response('blocked', statusCode: 403),
      (_) => _response('<html>ok</html>'),
    ]);
    var blockedCalls = 0;
    final client = _client(
      adapter,
      onBlocked: () async {
        blockedCalls++;
        return true;
      },
    );

    expect(await client.get('/'), '<html>ok</html>');
    expect(blockedCalls, 1);
    expect(adapter.requests, hasLength(2));
  });

  test('用户取消验证时抛出可展示的 Cloudflare 错误', () async {
    final adapter = _StubAdapter([
      (_) => _response('blocked', statusCode: 403),
    ]);
    final client = _client(adapter, onBlocked: () async => false);

    await expectLater(
      client.get('/'),
      throwsA(
        isA<HanimeException>().having(
          (error) => error.code,
          'code',
          HanimeErrorCode.blocked,
        ),
      ),
    );
    expect(adapter.requests, hasLength(1));
  });

  test('200 但内容是挑战页时同样进入验证流程', () async {
    final adapter = _StubAdapter([
      (_) => _response('<html><title>Just a moment...</title></html>'),
      (_) => _response('<html>ok</html>'),
    ]);
    var blockedCalls = 0;
    final client = _client(
      adapter,
      onBlocked: () async {
        blockedCalls++;
        return true;
      },
    );

    expect(await client.get('/'), '<html>ok</html>');
    expect(blockedCalls, 1);
  });

  test('HTTP 被拦时回落到 WebView 取页，不打扰用户', () async {
    final adapter = _StubAdapter([
      (_) => _response('blocked', statusCode: 403),
    ]);
    var blockedCalls = 0;
    final client = _client(
      adapter,
      webFetcher: _FakeFetcher('<html>from webview</html>'),
      onBlocked: () async {
        blockedCalls++;
        return true;
      },
    );

    expect(await client.get('/watch/1'), '<html>from webview</html>');
    expect(blockedCalls, 0);
  });

  test('WebView 里仍是挑战页时才弹验证', () async {
    final adapter = _StubAdapter([
      (_) => _response('blocked', statusCode: 403),
    ]);
    var blockedCalls = 0;
    final client = _client(
      adapter,
      webFetcher: _FakeFetcher('<html>Just a moment...</html>'),
      onBlocked: () async {
        blockedCalls++;
        return false;
      },
    );

    await expectLater(
      client.get('/'),
      throwsA(
        isA<HanimeException>().having(
          (error) => error.code,
          'code',
          HanimeErrorCode.blocked,
        ),
      ),
    );
    expect(blockedCalls, 1);
  });
}

class _FakeFetcher implements WebPageFetcher {
  _FakeFetcher(this.content);

  final String content;

  @override
  Future<String?> fetch(Uri uri, {required bool ajax}) async => content;
}

HanimeClient _client(
  HttpClientAdapter adapter, {
  String? Function()? cookieProvider,
  String? Function()? userAgentProvider,
  Future<bool> Function()? onBlocked,
  WebPageFetcher? webFetcher,
}) {
  final dio = Dio()..httpClientAdapter = adapter;
  return HanimeClient(
    baseUrl: 'https://example.com',
    dio: dio,
    minRequestInterval: Duration.zero,
    cookieProvider: cookieProvider,
    userAgentProvider: userAgentProvider,
    onBlocked: onBlocked,
    webFetcher: webFetcher,
  );
}

ResponseBody _response(String body, {int statusCode = 200}) {
  return ResponseBody.fromString(
    body,
    statusCode,
    headers: {
      Headers.contentTypeHeader: [Headers.textPlainContentType],
    },
  );
}

/// 按顺序返回预置响应，并记录每次请求头。
class _StubAdapter implements HttpClientAdapter {
  _StubAdapter(this._responses);

  final List<ResponseBody Function(RequestOptions)> _responses;
  final List<RequestOptions> requests = [];
  int _index = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final index = _index < _responses.length ? _index : _responses.length - 1;
    _index++;
    return _responses[index](options);
  }

  @override
  void close({bool force = false}) {}
}

/// 永远不返回响应，模拟代理 / TLS 握手卡死。
class _HangingAdapter implements HttpClientAdapter {
  int requests = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    requests++;
    return Completer<ResponseBody>().future;
  }

  @override
  void close({bool force = false}) {}
}
