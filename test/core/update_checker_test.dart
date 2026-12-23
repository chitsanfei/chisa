import 'dart:convert';
import 'dart:typed_data';

import 'package:chisa/core/app_info/update_checker.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('版本号规范化与比较', () {
    expect(normalizeVersion('v1.2.3+build.7'), '1.2.3');
    expect(normalizeVersion(' V0.1.0 '), '0.1.0');
    expect(normalizeVersion('1.0.0-beta.1+2'), '1.0.0-beta.1');

    expect(compareVersions('1.2.3', '1.2.3'), 0);
    expect(compareVersions('v1.2.3', '1.2.3'), 0);
    expect(compareVersions('1.10.0', '1.9.9'), greaterThan(0));
    expect(compareVersions('0.2.0', '0.1.0'), greaterThan(0));
    expect(compareVersions('0.1.0', '0.1.0+1'), 0);
    expect(compareVersions('1.0.0-beta', '1.0.0'), lessThan(0));
    expect(compareVersions('1.0.0', '1.0.0-rc.1'), greaterThan(0));
    expect(compareVersions('1.0.0-beta.2', '1.0.0-beta.10'), lessThan(0));
    expect(compareVersions('未知', '0.0.1'), lessThan(0));
  });

  test('GitHubUpdateChecker 解析 Release 并判断是否有更新', () async {
    final adapter = _FakeAdapter((options) async {
      return ResponseBody.fromString(
        jsonEncode({
          'tag_name': 'v0.2.0',
          'html_url': 'https://github.com/chitsanfei/chisa/releases/tag/v0.2.0',
          'body': '新增關於頁\n修正播放器手勢',
        }),
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    });
    final dio = Dio()..httpClientAdapter = adapter;
    final checker = GitHubUpdateChecker(dio: dio);

    final result = await checker.check('0.1.0+7');

    expect(
      adapter.lastOptions?.uri.toString(),
      'https://api.github.com/repos/chitsanfei/chisa/releases/latest',
    );
    expect(
      adapter.lastOptions?.headers['Accept'],
      'application/vnd.github+json',
    );
    expect(adapter.lastOptions?.headers['User-Agent'], 'chisa');
    expect(result.currentVersion, '0.1.0');
    expect(result.latestVersion, '0.2.0');
    expect(result.hasUpdate, isTrue);
    expect(result.releaseUrl, contains('/releases/tag/v0.2.0'));
    expect(result.releaseNotes, '新增關於頁\n修正播放器手勢');
  });

  test('GitHubUpdateChecker 同版本为最新并回退默认链接', () async {
    final adapter = _FakeAdapter((options) async {
      return ResponseBody.fromString(
        jsonEncode({'tag_name': '0.1.0'}),
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    });
    final dio = Dio()..httpClientAdapter = adapter;
    final checker = GitHubUpdateChecker(dio: dio);

    final result = await checker.check('v0.1.0');

    expect(result.hasUpdate, isFalse);
    expect(result.latestVersion, '0.1.0');
    expect(result.releaseNotes, isEmpty);
    expect(result.releaseUrl, 'https://github.com/chitsanfei/chisa/releases');
  });

  test('GitHubUpdateChecker 缺少 tag_name 时抛出格式错误', () async {
    final adapter = _FakeAdapter((options) async {
      return ResponseBody.fromString(
        jsonEncode({'html_url': 'https://example.test'}),
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    });
    final dio = Dio()..httpClientAdapter = adapter;
    final checker = GitHubUpdateChecker(dio: dio);

    await expectLater(checker.check('0.1.0'), throwsFormatException);
  });
}

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this._handler);

  final Future<ResponseBody> Function(RequestOptions options) _handler;
  RequestOptions? lastOptions;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    lastOptions = options;
    return _handler(options);
  }

  @override
  void close({bool force = false}) {}
}
