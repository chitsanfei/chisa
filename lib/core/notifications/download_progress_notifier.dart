import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 前台下载进度通知出口；测试通过 override 注入假实现断言调用。
abstract interface class DownloadProgressNotifier {
  Future<void> showProgress({
    required String title,
    required String content,
    required int received,
    required int total,
  });

  Future<void> cancel();
}

class NoopDownloadProgressNotifier implements DownloadProgressNotifier {
  const NoopDownloadProgressNotifier();

  @override
  Future<void> showProgress({
    required String title,
    required String content,
    required int received,
    required int total,
  }) async {}

  @override
  Future<void> cancel() async {}
}

/// Android 前台服务式进度通知（同一条通知原地更新，不响铃）。
///
/// 仅作前台下载的可见进度；应用切后台后由系统继续约束，不声明后台服务。
class LocalDownloadProgressNotifier implements DownloadProgressNotifier {
  LocalDownloadProgressNotifier({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  static const notificationId = 8101;

  final FlutterLocalNotificationsPlugin _plugin;
  Future<void>? _initializing;
  bool _ready = false;

  Future<void> _ensureReady() async {
    if (_ready) return;
    if (defaultTargetPlatform != TargetPlatform.android) return;
    _initializing ??= _init();
    await _initializing;
  }

  Future<void> _init() async {
    try {
      await _plugin.initialize(
        const InitializationSettings(
          android: AndroidInitializationSettings('ic_notification'),
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
      );
      await _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.requestNotificationsPermission();
      _ready = true;
    } catch (_) {
      // 桌面 / 测试环境没有平台实现时保持 no-op。
    }
  }

  @override
  Future<void> showProgress({
    required String title,
    required String content,
    required int received,
    required int total,
  }) async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _ensureReady();
      if (!_ready) return;
      final hasTotal = total > 0;
      final progress = hasTotal ? received.clamp(0, total) : 0;
      final details = NotificationDetails(
        android: AndroidNotificationDetails(
          'download_progress',
          '下载进度',
          channelDescription: '离线下载进行中的前台进度通知',
          importance: Importance.low,
          priority: Priority.low,
          ongoing: true,
          autoCancel: false,
          onlyAlertOnce: true,
          showProgress: hasTotal,
          maxProgress: hasTotal ? total : 0,
          progress: progress,
          icon: 'ic_notification',
        ),
      );
      await _plugin.show(notificationId, title, content, details);
    } catch (_) {
      // 通知不可用时不影响下载本身。
    }
  }

  @override
  Future<void> cancel() async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    try {
      if (!_ready) return;
      await _plugin.cancel(notificationId);
    } catch (_) {
      // 同上。
    }
  }
}

final downloadProgressNotifierProvider = Provider<DownloadProgressNotifier>((
  ref,
) {
  return LocalDownloadProgressNotifier();
});
