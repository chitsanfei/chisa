import 'dart:async';

import 'package:dio/dio.dart';

import 'hanime_exception.dart';
import 'webview_fetcher.dart';

/// 剥掉 dio，仓库层只依赖这个接口，测试可以注入固定 HTML。
abstract interface class HanimeTransport {
  Future<String> get(
    String path, {
    Map<String, String>? query,
    bool ajax = false,
  });
}

/// 浏览器 UA + 低频、有限重试的 GET 客户端。
///
/// 只做只读请求；不登录、不并发轰炸。会话来自 WebView 验证（Cookie + 真实
/// UA），遇到 403 / 挑战页时调用 [onBlocked] 让用户验证后重试一次。
class HanimeClient implements HanimeTransport {
  HanimeClient({
    required String baseUrl,
    Dio? dio,
    Duration minRequestInterval = const Duration(milliseconds: 350),
    Duration attemptTimeout = const Duration(seconds: 20),
    int maxAttempts = 3,
    String? Function()? cookieProvider,
    String? Function()? userAgentProvider,
    Future<bool> Function()? onBlocked,
    WebPageFetcher? webFetcher,
  }) : _dio = dio ?? Dio(),
       _baseUrl = baseUrl,
       _minInterval = minRequestInterval,
       // ignore: prefer_initializing_formals
       _attemptTimeout = attemptTimeout,
       // ignore: prefer_initializing_formals
       _maxAttempts = maxAttempts,
       // ignore: prefer_initializing_formals
       _cookieProvider = cookieProvider,
       // ignore: prefer_initializing_formals
       _userAgentProvider = userAgentProvider,
       // ignore: prefer_initializing_formals
       _onBlocked = onBlocked,
       // ignore: prefer_initializing_formals
       _webFetcher = webFetcher {
    _dio.options
      ..baseUrl = baseUrl
      ..connectTimeout = const Duration(seconds: 15)
      ..receiveTimeout = const Duration(seconds: 25)
      ..sendTimeout = const Duration(seconds: 15)
      ..responseType = ResponseType.plain;
  }

  static const _browserUserAgent =
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/142.0.0.0 Safari/537.36';

  final Dio _dio;
  final String _baseUrl;
  final Duration _minInterval;
  final Duration _attemptTimeout;
  final int _maxAttempts;
  final String? Function()? _cookieProvider;
  final String? Function()? _userAgentProvider;
  final Future<bool> Function()? _onBlocked;
  final WebPageFetcher? _webFetcher;

  DateTime _lastRequestAt = DateTime.fromMillisecondsSinceEpoch(0);
  int _requestCount = 0;

  @override
  Future<String> get(
    String path, {
    Map<String, String>? query,
    bool ajax = false,
  }) async {
    Object? lastFailure;
    var verificationTried = false;

    for (var attempt = 1; attempt <= _maxAttempts; attempt++) {
      await _throttle();
      try {
        return await _request(path, query: query, ajax: ajax);
      } on HanimeException catch (error) {
        if (error.code != HanimeErrorCode.blocked) rethrow;

        // 真实浏览器网络栈能过、HTTP 指纹被拦时，直接用 WebView 取页面。
        final viaWeb = await _fetchViaWebView(path, query: query, ajax: ajax);
        if (viaWeb != null) return viaWeb;

        final onBlocked = _onBlocked;
        if (!verificationTried && onBlocked != null) {
          verificationTried = true;
          final verified = await onBlocked();
          if (verified) {
            // 验证后优先再试一次 WebView 取页面，其次才是 HTTP 重试。
            final afterWeb = await _fetchViaWebView(
              path,
              query: query,
              ajax: ajax,
            );
            if (afterWeb != null) return afterWeb;

            await _throttle();
            try {
              return await _request(path, query: query, ajax: ajax);
            } on DioException catch (error) {
              throw _toException(error);
            } on TimeoutException catch (error) {
              throw _toException(error);
            } on HanimeException {
              rethrow;
            }
          }
        }
        rethrow;
      } on DioException catch (error) {
        lastFailure = error;
        if (!_isRetryable(error) || attempt == _maxAttempts) break;
        await Future<void>.delayed(Duration(milliseconds: 700 * attempt));
      } on TimeoutException catch (error) {
        lastFailure = error;
        if (attempt == _maxAttempts) break;
        await Future<void>.delayed(Duration(milliseconds: 700 * attempt));
      }
    }

    throw _toException(lastFailure);
  }

  Future<String> _request(
    String path, {
    Map<String, String>? query,
    required bool ajax,
  }) async {
    try {
      final response = await _dio
          .get<String>(
            path,
            queryParameters: query,
            options: Options(
              responseType: ResponseType.plain,
              headers: _headers(ajax: ajax),
            ),
          )
          // dio 的超时只覆盖连接/收发阶段；代理或 TLS 握手卡住时不会触发，
          // 这里再兜一层总时长，避免界面无限转圈。
          .timeout(
            _attemptTimeout,
            onTimeout: () =>
                throw TimeoutException('请求超时', _attemptTimeout),
          );

      final body = response.data ?? '';
      if (_looksLikeChallenge(body)) {
        throw const HanimeException(HanimeErrorCode.blocked);
      }
      if (body.trim().isEmpty) {
        throw const HanimeException(
          HanimeErrorCode.parse,
          params: {'reason': 'empty'},
        );
      }
      return body;
    } on DioException catch (error) {
      // 挑战 / 403 立即分类，交给上层走 WebView 回落；其余留给重试循环。
      if (_isChallengeResponse(error)) throw _toException(error);
      rethrow;
    }
  }

  /// 指纹只使用真实会话：WebView 的 UA + 它拿到的全部 Cookie。
  /// 不伪造 `sec-ch-ua`，避免和 WebView 的客户端提示不一致。
  Map<String, String> _headers({required bool ajax}) {
    final userAgent = _userAgentProvider?.call() ?? _browserUserAgent;
    final cookies = _cookieProvider?.call();
    return {
      'User-Agent': userAgent,
      'Accept-Language': 'zh-TW,zh;q=0.9,en;q=0.6',
      'Referer': '$_baseUrl/',
      if (cookies != null && cookies.isNotEmpty) 'Cookie': cookies,
      'Accept': ajax
          ? 'application/json, text/javascript, */*; q=0.01'
          : 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
      'Sec-Fetch-Dest': ajax ? 'empty' : 'document',
      'Sec-Fetch-Mode': ajax ? 'cors' : 'navigate',
      'Sec-Fetch-Site': ajax ? 'same-origin' : 'none',
      if (!ajax) 'Sec-Fetch-User': '?1',
      if (!ajax) 'Upgrade-Insecure-Requests': '1',
      if (ajax) 'X-Requested-With': 'XMLHttpRequest',
    };
  }

  Future<void> _throttle() async {
    final earliest = _lastRequestAt.add(_minInterval);
    final now = DateTime.now();
    if (now.isBefore(earliest)) {
      await Future<void>.delayed(earliest.difference(now));
    }
    _lastRequestAt = DateTime.now();
    _requestCount++;
  }

  /// 用 WebView 的浏览器网络栈取同一页面；失败 / 仍是挑战页时返回 null。
  Future<String?> _fetchViaWebView(
    String path, {
    Map<String, String>? query,
    required bool ajax,
  }) async {
    final fetcher = _webFetcher;
    if (fetcher == null) return null;
    try {
      final content = await fetcher
          .fetch(_uriFor(path, query), ajax: ajax)
          .timeout(const Duration(seconds: 40));
      if (content == null || content.trim().isEmpty) return null;
      if (_looksLikeChallenge(content)) return null;
      return content;
    } catch (_) {
      return null;
    }
  }

  Uri _uriFor(String path, Map<String, String>? query) {
    final uri = Uri.parse(_baseUrl).resolve(path);
    if (query == null || query.isEmpty) return uri;
    return uri.replace(queryParameters: {...uri.queryParameters, ...query});
  }

  bool _isRetryable(DioException error) {
    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.connectionError:
      case DioExceptionType.unknown:
      case DioExceptionType.transformTimeout:
        return true;
      case DioExceptionType.badResponse:
        final status = error.response?.statusCode ?? 0;
        return status == 429 ||
            status == 500 ||
            status == 502 ||
            status == 503 ||
            status == 504;
      case DioExceptionType.badCertificate:
      case DioExceptionType.cancel:
        return false;
    }
  }

  bool _isChallengeResponse(DioException error) {
    final status = error.response?.statusCode;
    if (status == 403) return true;
    final body = error.response?.data;
    return body is String && _looksLikeChallenge(body);
  }

  bool _looksLikeChallenge(String body) {
    if (body.contains('Just a moment...')) return true;
    if (body.contains('id="challenge-form"')) return true;
    if (body.contains('cf-challenge-running')) return true;
    if (body.contains('cf-turnstile')) return true;
    if (body.contains('challenge-platform')) return true;
    if (body.contains('cf-error-details')) return true;
    return false;
  }

  HanimeException _toException(Object? error) {
    if (error is HanimeException) return error;
    if (error is TimeoutException) {
      return HanimeException(HanimeErrorCode.timeout, cause: error);
    }
    if (error is DioException) {
      final status = error.response?.statusCode;
      if (status == 403) {
        return HanimeException(
          HanimeErrorCode.blocked,
          params: {'status': status},
          cause: error,
        );
      }
      if (status == 404) {
        return HanimeException(
          HanimeErrorCode.notFound,
          params: {'status': status},
          cause: error,
        );
      }
      switch (error.type) {
        case DioExceptionType.connectionTimeout:
        case DioExceptionType.sendTimeout:
        case DioExceptionType.receiveTimeout:
        case DioExceptionType.transformTimeout:
          return HanimeException(HanimeErrorCode.timeout, cause: error);
        case DioExceptionType.connectionError:
        case DioExceptionType.unknown:
          return HanimeException(HanimeErrorCode.offline, cause: error);
        case DioExceptionType.badResponse:
          return HanimeException(
            HanimeErrorCode.offline,
            params: {'status': status},
            cause: error,
          );
        case DioExceptionType.badCertificate:
        case DioExceptionType.cancel:
          return HanimeException(HanimeErrorCode.offline, cause: error);
      }
    }
    return HanimeException(HanimeErrorCode.unknown, cause: error);
  }

  /// 便于调试：本次会话实际发出的 GET 数。
  int get requestCount => _requestCount;

  String get baseUrl => _baseUrl;
}
