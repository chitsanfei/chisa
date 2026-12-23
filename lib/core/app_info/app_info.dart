import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// 运行时的真实包版本（来自 pubspec / 原生 bundle）。
class AppInfo {
  const AppInfo({required this.version, required this.buildNumber});

  final String version;
  final String buildNumber;

  String get label =>
      buildNumber.isEmpty ? version : '$version (build $buildNumber)';
}

/// 读取失败时给出可读占位，避免「关于」区域出现空白。
final appInfoProvider = FutureProvider<AppInfo>((ref) async {
  try {
    final info = await PackageInfo.fromPlatform();
    return AppInfo(version: info.version, buildNumber: info.buildNumber);
  } catch (_) {
    return const AppInfo(version: '未知', buildNumber: '');
  }
});
