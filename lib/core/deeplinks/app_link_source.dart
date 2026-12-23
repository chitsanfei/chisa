import 'package:app_links/app_links.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 深链来源抽象，便于测试注入。
abstract interface class AppLinkSource {
  Future<Uri?> getInitialLink();
  Stream<Uri> get linkStream;
}

/// 基于 app_links 的平台实现。
///
/// 桌面 / 测试环境没有平台通道时吞掉异常，不影响启动。
class PlatformAppLinkSource implements AppLinkSource {
  PlatformAppLinkSource() : _links = AppLinks();

  final AppLinks _links;

  @override
  Future<Uri?> getInitialLink() async {
    try {
      return await _links.getInitialLink();
    } catch (_) {
      return null;
    }
  }

  @override
  Stream<Uri> get linkStream {
    try {
      return _links.uriLinkStream.handleError((Object _, StackTrace _) {});
    } catch (_) {
      return const Stream<Uri>.empty();
    }
  }
}

final appLinkSourceProvider = Provider<AppLinkSource>((ref) {
  return PlatformAppLinkSource();
});
