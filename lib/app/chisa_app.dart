import 'dart:async';

import 'package:flutter/services.dart';
import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../core/deeplinks/app_link_source.dart';
import '../core/deeplinks/deep_link.dart';
import '../core/i18n/app_strings.dart';
import '../core/i18n/language_settings.dart';
import '../core/session/session_recovery.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/dynamic_color.dart';
import '../core/theme/theme_appearance.dart';
import '../core/theme/theme_mode_controller.dart';
import '../data/providers/hanime_providers.dart';
import '../data/remote/webview_fetcher.dart';
import '../features/age_gate/age_gate.dart';
import '../features/cloudflare/cloudflare_gate.dart';
import 'home_widget_sync_host.dart';
import 'router.dart';
import 'session_recovery_overlay.dart';

class ChisaApp extends ConsumerStatefulWidget {
  const ChisaApp({super.key});

  @override
  ConsumerState<ChisaApp> createState() => _ChisaAppState();
}

class _ChisaAppState extends ConsumerState<ChisaApp>
    with WidgetsBindingObserver {
  StreamSubscription<Uri>? _linkSubscription;
  String? _lastHandledLink;
  DateTime? _lastHandledAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    appRouter.routerDelegate.addListener(_recordRoute);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _recordRoute();
      unawaited(_handleInitialLink());
    });
    _listenForLinks();
  }

  @override
  void dispose() {
    unawaited(_linkSubscription?.cancel());
    appRouter.routerDelegate.removeListener(_recordRoute);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _listenForLinks() {
    try {
      final source = ref.read(appLinkSourceProvider);
      _linkSubscription = source.linkStream.listen(
        _handleDeepLink,
        onError: (Object _, StackTrace _) {},
      );
    } catch (_) {
      // 平台不支持深链时忽略。
    }
  }

  Future<void> _handleInitialLink() async {
    try {
      final uri = await ref.read(appLinkSourceProvider).getInitialLink();
      if (uri != null) _handleDeepLink(uri);
    } catch (_) {
      // 读取初始链接失败不影响正常启动。
    }
  }

  void _handleDeepLink(Uri uri) {
    final location = locationForDeepLink(uri);
    if (location == null) return;
    final now = DateTime.now();
    // app_links 在 Android 上会同时通过 getInitialLink 与事件流送达同一条链接。
    if (_lastHandledLink == location &&
        _lastHandledAt != null &&
        now.difference(_lastHandledAt!) < const Duration(seconds: 2)) {
      return;
    }
    _lastHandledLink = location;
    _lastHandledAt = now;
    appRouter.go(location);
  }

  void _recordRoute() {
    final route = appRouter.routerDelegate.currentConfiguration.uri.toString();
    unawaited(ref.read(sessionRecoveryProvider.notifier).recordRoute(route));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final notifier = ref.read(sessionRecoveryProvider.notifier);
    switch (state) {
      case AppLifecycleState.resumed:
        unawaited(notifier.markStarted());
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
        unawaited(notifier.markCleanExit());
      case AppLifecycleState.inactive:
      case AppLifecycleState.hidden:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final mode = ref.watch(appThemeModeProvider);
    final appearance = ref.watch(themeAppearanceProvider);
    final language = ref.watch(appLanguageProvider);
    final palette = appearance.dynamicColor
        ? ref.watch(dynamicPaletteProvider).asData?.value
        : null;

    return MaterialApp.router(
      title: 'chisa',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(palette: palette),
      darkTheme: AppTheme.dark(
        amoled: appearance.amoledBlack,
        palette: palette,
      ),
      themeMode: mode,
      locale: language.locale,
      supportedLocales: AppStrings.supportedLocales,
      localizationsDelegates: const [
        AppStrings.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      // 状态栏图标跟随当前主题，浅色下也能看清。
      builder: (context, child) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final content = AnnotatedRegion<SystemUiOverlayStyle>(
          value:
              (isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
                  .copyWith(
                    statusBarColor: Colors.transparent,
                    systemNavigationBarColor: Colors.transparent,
                    systemNavigationBarIconBrightness: isDark
                        ? Brightness.light
                        : Brightness.dark,
                    systemNavigationBarContrastEnforced: false,
                  ),
          child: HomeWidgetSyncHost(
            child: AgeGate(
              child: CloudflareGate(
                child: SessionRecoveryOverlay(
                  child: child ?? const SizedBox.shrink(),
                ),
              ),
            ),
          ),
        );

        // WebView 取页桥只在支持 WebView 的平台挂载；测试 / 桌面直接跳过。
        if (WebViewPlatform.instance == null) return content;
        return WebViewFetchHost(
          bridge: ref.watch(webViewFetchBridgeProvider),
          child: content,
        );
      },
      routerConfig: appRouter,
    );
  }
}
