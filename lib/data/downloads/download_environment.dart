import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:disk_space_plus/disk_space_plus.dart';

/// 下载策略的平台边界：Wi-Fi 判断、剩余空间与远端文件大小。
///
/// 全部返回“未知”而不是抛错，网络或插件异常不应阻止 UI 给出明确提示。
abstract interface class DownloadEnvironment {
  Future<bool> isWifi();

  Future<int?> freeBytes();

  Future<int?> probeSize(String url);
}

class SystemDownloadEnvironment implements DownloadEnvironment {
  SystemDownloadEnvironment({Dio? dio}) : _dio = dio ?? Dio();

  final Dio _dio;

  @override
  Future<bool> isWifi() async {
    try {
      final results = await Connectivity().checkConnectivity();
      return results.contains(ConnectivityResult.wifi) ||
          results.contains(ConnectivityResult.ethernet);
    } catch (_) {
      // 插件不可用时放行，避免把“无法判断”当成“不是 Wi-Fi”。
      return true;
    }
  }

  @override
  Future<int?> freeBytes() async {
    try {
      // 插件在 Android/iOS 上返回的是 MB，需要换算成字节再和文件大小比较。
      final megabytes = await DiskSpacePlus().getFreeDiskSpace;
      if (megabytes == null) return null;
      return (megabytes * 1024 * 1024).round();
    } catch (_) {
      return null;
    }
  }

  @override
  Future<int?> probeSize(String url) async {
    try {
      final response = await _dio.head<void>(
        url,
        options: Options(
          followRedirects: true,
          validateStatus: (status) => status != null && status < 500,
        ),
      );
      final raw = response.headers.value(Headers.contentLengthHeader);
      return int.tryParse(raw ?? '');
    } catch (_) {
      return null;
    }
  }
}
