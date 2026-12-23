import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/film.dart';

/// 本地通知出口；抽成接口让标签订阅逻辑可以在测试里断言通知条数。
abstract interface class NotificationService {
  Future<void> showNewFilm(Film film, {required String matchedTag});
}

class NoopNotificationService implements NotificationService {
  const NoopNotificationService();

  @override
  Future<void> showNewFilm(Film film, {required String matchedTag}) async {}
}

/// flutter_local_notifications 实现。初始化 / 推送失败都静默降级，
/// 不让通知通道影响首页与搜索的加载。
class LocalNotificationService implements NotificationService {
  LocalNotificationService({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  Future<void>? _initializing;
  bool _ready = false;

  Future<void> _init() async {
    try {
      const settings = InitializationSettings(
        android: AndroidInitializationSettings('ic_notification'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: true,
          requestBadgePermission: true,
          requestSoundPermission: true,
        ),
      );
      await _plugin.initialize(settings);
      if (defaultTargetPlatform == TargetPlatform.android) {
        await _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >()
            ?.requestNotificationsPermission();
      }
      _ready = true;
    } catch (_) {
      // 桌面 / 测试环境没有平台实现时保持 no-op。
    }
  }

  Future<void> _ensureReady() async {
    if (_ready) return;
    _initializing ??= _init();
    await _initializing;
  }

  @override
  Future<void> showNewFilm(Film film, {required String matchedTag}) async {
    try {
      await _ensureReady();
      if (!_ready) return;
      const details = NotificationDetails(
        android: AndroidNotificationDetails(
          'tag_subscriptions',
          '标签订阅',
          channelDescription: '订阅的标签出现新片时提醒',
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(),
      );
      await _plugin.show(
        film.id.hashCode & 0x7fffffff,
        '订阅标签「$matchedTag」有新片',
        film.title,
        details,
        payload: '/watch/${film.id}',
      );
    } catch (_) {
      // 通知失败不影响应用主流程。
    }
  }
}

/// 测试通过 override 注入内存实现。
final notificationServiceProvider = Provider<NotificationService>((ref) {
  return LocalNotificationService();
});
