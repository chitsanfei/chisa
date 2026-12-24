import 'package:material_ui/material_ui.dart';

import '../navigation/chisa_page_transitions.dart';
import 'app_colors.dart';
import 'dynamic_color.dart';

abstract final class AppTheme {
  static ThemeData dark({bool amoled = false, DynamicPalette? palette}) {
    var colors = amoled ? AppColors.darkAmoled : AppColors.dark;
    if (palette != null) {
      colors = colors.withDynamicPalette(palette, isDark: true);
    }
    return _build(Brightness.dark, colors);
  }

  static ThemeData light({DynamicPalette? palette}) {
    var colors = AppColors.light;
    if (palette != null) {
      colors = colors.withDynamicPalette(palette, isDark: false);
    }
    return _build(Brightness.light, colors);
  }

  static ThemeData _build(Brightness brightness, AppColors colors) {
    final isDark = brightness == Brightness.dark;
    final scheme =
        ColorScheme.fromSeed(
          seedColor: colors.accent,
          brightness: brightness,
        ).copyWith(
          primary: colors.accent,
          onPrimary: colors.onAccent,
          primaryContainer: isDark
              ? const Color(0xFF3A1220)
              : const Color(0xFFFBDCE2),
          onPrimaryContainer: colors.accentSoft,
          secondary: colors.warm,
          onSecondary: isDark ? const Color(0xFF1C1105) : Colors.white,
          tertiary: colors.cool,
          onTertiary: isDark ? const Color(0xFF04141C) : Colors.white,
          surface: colors.surface,
          onSurface: colors.textPrimary,
          surfaceContainerHighest: colors.surfaceHigh,
          onSurfaceVariant: colors.textSecondary,
          error: isDark ? const Color(0xFFFF6B6B) : const Color(0xFFB3261E),
          onError: Colors.white,
          outline: colors.cardBorder,
          outlineVariant: colors.cardBorder,
        );

    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: Colors.transparent,
      canvasColor: Colors.transparent,
      splashFactory: NoSplash.splashFactory,
      extensions: [colors],
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: ChisaAndroidPageTransitionsBuilder(),
          TargetPlatform.fuchsia: _ChisaPageTransitionsBuilder(),
          TargetPlatform.linux: _ChisaPageTransitionsBuilder(),
          TargetPlatform.windows: _ChisaPageTransitionsBuilder(),
          TargetPlatform.iOS: chisaCupertinoPageTransitionsBuilder,
          TargetPlatform.macOS: chisaCupertinoPageTransitionsBuilder,
        },
      ),
    );

    final text = base.textTheme.apply(
      bodyColor: colors.textPrimary,
      displayColor: colors.textPrimary,
      fontFamilyFallback: const [
        'PingFang SC',
        'Noto Sans CJK SC',
        'Noto Sans SC',
        'Microsoft YaHei',
        'Heiti SC',
      ],
    );

    return base.copyWith(
      textTheme: text.copyWith(
        displaySmall: text.displaySmall?.copyWith(
          fontWeight: FontWeight.w800,
          letterSpacing: -0.6,
          height: 1.05,
        ),
        headlineMedium: text.headlineMedium?.copyWith(
          fontWeight: FontWeight.w700,
          letterSpacing: -0.4,
        ),
        headlineSmall: text.headlineSmall?.copyWith(
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
        titleLarge: text.titleLarge?.copyWith(
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
        ),
        titleMedium: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
        bodyMedium: text.bodyMedium?.copyWith(height: 1.35),
        labelLarge: text.labelLarge?.copyWith(fontWeight: FontWeight.w600),
      ),
      iconTheme: IconThemeData(color: colors.textPrimary, size: 22),
      dividerTheme: DividerThemeData(
        color: colors.cardBorder,
        thickness: 1,
        space: 1,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colors.surfaceHigh,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: TextStyle(
          color: colors.textPrimary,
          fontSize: 18,
          fontWeight: FontWeight.w700,
        ),
        contentTextStyle: TextStyle(
          color: colors.textSecondary,
          fontSize: 14,
          height: 1.45,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: isDark
            ? const Color(0xFF241D2A)
            : const Color(0xFF2B242B),
        contentTextStyle: const TextStyle(color: Colors.white, fontSize: 13),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: colors.accent,
        selectionColor: colors.accent.withValues(alpha: 0.35),
        selectionHandleColor: colors.accent,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return Colors.white;
          return isDark ? const Color(0xFFB3AAB0) : const Color(0xFF8A8085);
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return colors.accent.withValues(alpha: isDark ? 0.55 : 0.70);
          }
          return colors.textPrimary.withValues(alpha: 0.10);
        }),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
    );
  }
}

/// 统一的页面转场：轻微上浮 + 淡入；降低动效时直接切换。
class _ChisaPageTransitionsBuilder extends PageTransitionsBuilder {
  const _ChisaPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (route.isFirst ||
        (MediaQuery.maybeDisableAnimationsOf(context) ?? false)) {
      return child;
    }

    final curved = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.025),
          end: Offset.zero,
        ).animate(curved),
        child: child,
      ),
    );
  }
}
