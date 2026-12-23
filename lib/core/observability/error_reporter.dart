import 'package:sentry_flutter/sentry_flutter.dart';

/// 统一的上报分类，便于在 Sentry 里按 tag 过滤。
enum ErrorCategory { network, parse, playback, storage, unknown }

/// 错误上报入口。生产环境走 Sentry；未配置 DSN 时是空实现。
abstract interface class ErrorReporter {
  Future<void> report(
    Object error,
    StackTrace stack, {
    required ErrorCategory category,
    Map<String, Object?>? context,
  });
}

class NoopErrorReporter implements ErrorReporter {
  const NoopErrorReporter();

  @override
  Future<void> report(
    Object error,
    StackTrace stack, {
    required ErrorCategory category,
    Map<String, Object?>? context,
  }) async {}
}

class SentryErrorReporter implements ErrorReporter {
  const SentryErrorReporter();

  @override
  Future<void> report(
    Object error,
    StackTrace stack, {
    required ErrorCategory category,
    Map<String, Object?>? context,
  }) async {
    await Sentry.captureException(
      error,
      stackTrace: stack,
      withScope: (scope) {
        scope.setTag('chisa.category', category.name);
        if (context != null && context.isNotEmpty) {
          scope.setContexts('chisa.context', context);
        }
      },
    );
  }
}

/// 进程级错误上报。DSN 通过 `--dart-define=SENTRY_DSN=...` 注入，不写进仓库。
class AppErrorReporter {
  AppErrorReporter._();

  static const String dsn = String.fromEnvironment('SENTRY_DSN');
  static const String environment = String.fromEnvironment(
    'SENTRY_ENVIRONMENT',
    defaultValue: 'production',
  );

  static ErrorReporter instance = const NoopErrorReporter();

  static bool get enabled => dsn.isNotEmpty;

  /// 有 DSN 时初始化 Sentry 并让它在 [appRunner] 里启动 App；
  /// 没有 DSN 时直接启动，所有上报走空实现。
  static Future<void> init({required Future<void> Function() appRunner}) async {
    if (!enabled) {
      await appRunner();
      return;
    }

    await SentryFlutter.init((options) {
      options
        ..dsn = dsn
        ..environment = environment
        ..sendDefaultPii = false
        ..tracesSampleRate = 0;
    }, appRunner: appRunner);
    instance = const SentryErrorReporter();
  }
}
