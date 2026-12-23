import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 一次检查更新的结果；失败由调用方捕获异常，不伪装成「已是最新」。
class UpdateCheckResult {
  const UpdateCheckResult({
    required this.currentVersion,
    required this.latestVersion,
    required this.hasUpdate,
    required this.releaseUrl,
    required this.releaseNotes,
  });

  final String currentVersion;
  final String latestVersion;
  final bool hasUpdate;
  final String releaseUrl;
  final String releaseNotes;
}

/// 检查更新的抽象，方便测试注入；默认实现查询 GitHub Releases。
abstract class UpdateChecker {
  Future<UpdateCheckResult> check(String currentVersion);
}

/// 查询 `chitsanfei/chisa` 最新正式 Release；只做版本比较与信息展示，
/// 不下载或静默安装安装包。
class GitHubUpdateChecker implements UpdateChecker {
  GitHubUpdateChecker({Dio? dio, this.repository = 'chitsanfei/chisa'})
    : _dio = dio ?? Dio();

  final Dio _dio;
  final String repository;

  @override
  Future<UpdateCheckResult> check(String currentVersion) async {
    final response = await _dio.get<Map<String, dynamic>>(
      'https://api.github.com/repos/$repository/releases/latest',
      options: Options(
        headers: const {
          'Accept': 'application/vnd.github+json',
          'User-Agent': 'chisa',
        },
      ),
    );
    final data = response.data;
    final tag = (data?['tag_name'] as String?)?.trim() ?? '';
    if (tag.isEmpty) {
      throw const FormatException('GitHub release is missing tag_name');
    }
    final latest = normalizeVersion(tag);
    final releaseUrl = (data?['html_url'] as String?)?.trim().isNotEmpty == true
        ? (data!['html_url'] as String).trim()
        : 'https://github.com/$repository/releases';
    final releaseNotes = (data?['body'] as String?)?.trim() ?? '';
    return UpdateCheckResult(
      currentVersion: normalizeVersion(currentVersion),
      latestVersion: latest,
      hasUpdate: compareVersions(latest, currentVersion) > 0,
      releaseUrl: releaseUrl,
      releaseNotes: releaseNotes,
    );
  }
}

final updateCheckerProvider = Provider<UpdateChecker>(
  (ref) => GitHubUpdateChecker(),
);

/// 去掉 `v` 前缀与 `+build` 元数据，便于展示和比较。
String normalizeVersion(String version) {
  var value = version.trim();
  if (value.startsWith('v') || value.startsWith('V')) {
    value = value.substring(1);
  }
  final plus = value.indexOf('+');
  if (plus >= 0) value = value.substring(0, plus);
  return value.trim();
}

/// 简单的语义化版本比较：先比较 major.minor.patch，再按预发布后缀判断
/// （`1.0.0-beta` 低于 `1.0.0`）。无法解析的数字段按 0 处理。
int compareVersions(String a, String b) {
  final left = _ParsedVersion.parse(a);
  final right = _ParsedVersion.parse(b);
  for (var i = 0; i < 3; i++) {
    final diff = left.numbers[i].compareTo(right.numbers[i]);
    if (diff != 0) return diff;
  }
  if (left.prerelease == right.prerelease) return 0;
  if (left.prerelease == null) return 1;
  if (right.prerelease == null) return -1;
  final leftParts = left.prerelease!.split('.');
  final rightParts = right.prerelease!.split('.');
  final length = leftParts.length > rightParts.length
      ? leftParts.length
      : rightParts.length;
  for (var i = 0; i < length; i++) {
    if (i >= leftParts.length) return -1;
    if (i >= rightParts.length) return 1;
    final leftNumber = int.tryParse(leftParts[i]);
    final rightNumber = int.tryParse(rightParts[i]);
    if (leftNumber != null && rightNumber != null) {
      final diff = leftNumber.compareTo(rightNumber);
      if (diff != 0) return diff;
    } else if (leftNumber != null) {
      return -1;
    } else if (rightNumber != null) {
      return 1;
    } else {
      final diff = leftParts[i].compareTo(rightParts[i]);
      if (diff != 0) return diff;
    }
  }
  return 0;
}

class _ParsedVersion {
  const _ParsedVersion(this.numbers, this.prerelease);

  factory _ParsedVersion.parse(String raw) {
    final normalized = normalizeVersion(raw);
    final dash = normalized.indexOf('-');
    final core = dash >= 0 ? normalized.substring(0, dash) : normalized;
    final prerelease = dash >= 0 ? normalized.substring(dash + 1).trim() : null;
    final parts = core.split('.');
    final numbers = List<int>.generate(3, (index) {
      if (index >= parts.length) return 0;
      final match = RegExp(r'^\d+').firstMatch(parts[index]);
      return match == null ? 0 : int.tryParse(match.group(0)!) ?? 0;
    });
    return _ParsedVersion(
      numbers,
      prerelease == null || prerelease.isEmpty ? null : prerelease,
    );
  }

  final List<int> numbers;
  final String? prerelease;
}
