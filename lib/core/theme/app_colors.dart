import 'package:material_ui/material_ui.dart';

import 'dynamic_color.dart';

/// chisa 的配色 token，随主题（深色 / 浅色）切换。
///
/// 深色是默认的影院风格：冷近黑底 + 玫瑰红强调。
/// 浅色是暖白纸感：暖白底、深色文字、同一套玫瑰强调色压暗以保证对比度。
/// 页面通过 [AppColors.of] / `context.colors` 读取，不要直接写死颜色。
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.background,
    required this.backgroundTop,
    required this.surface,
    required this.surfaceHigh,
    required this.accent,
    required this.accentSoft,
    required this.warm,
    required this.cool,
    required this.onAccent,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.glassTint,
    required this.glassEdge,
    required this.glassRimBase,
    required this.glassSheen,
    required this.glassInnerShadow,
    required this.glassTintScale,
    required this.onGlassPrimary,
    required this.onGlassSecondary,
    required this.cardSurface,
    required this.cardBorder,
    required this.shadowSoft,
    required this.shadowStrong,
    required this.ambientGlowA,
    required this.ambientGlowB,
    required this.ambientGlowC,
    required this.ambientVignette,
  });

  final Color background;
  final Color backgroundTop;
  final Color surface;
  final Color surfaceHigh;

  final Color accent;
  final Color accentSoft;
  final Color warm;
  final Color cool;
  final Color onAccent;

  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;

  /// 玻璃的染色与边缘。
  final Color glassTint;
  final Color glassEdge;

  /// 浅色下用一圈极淡的深色描边给玻璃定界；深色下透明。
  final Color glassRimBase;

  /// 玻璃左上高光强度、底部内阴影强度（乘在固定色上）。
  final double glassSheen;
  final double glassInnerShadow;

  /// 玻璃 tint 的倍数：浅色主题把玻璃调得更实，压在深色海报上也不糊。
  final double glassTintScale;

  /// 玻璃上的文字。
  final Color onGlassPrimary;
  final Color onGlassSecondary;

  /// 卡片 / 胶囊的背景与描边。
  final Color cardSurface;
  final Color cardBorder;

  final Color shadowSoft;
  final Color shadowStrong;

  /// 氛围背景的三团辉光与暗角。
  final Color ambientGlowA;
  final Color ambientGlowB;
  final Color ambientGlowC;
  final Color ambientVignette;

  static const AppColors dark = AppColors(
    background: Color(0xFF07060B),
    backgroundTop: Color(0xFF0E0B14),
    surface: Color(0xFF14111B),
    surfaceHigh: Color(0xFF1D1924),
    accent: Color(0xFFFF5C7D),
    accentSoft: Color(0xFFFF8FA6),
    warm: Color(0xFFFFB870),
    cool: Color(0xFF8FD6FF),
    onAccent: Color(0xFF20060D),
    textPrimary: Color(0xFFF4EFE8),
    textSecondary: Color(0xFFAFA6A0),
    textTertiary: Color(0xFF8A827D),
    glassTint: Color(0xFFF6F0FF),
    glassEdge: Color(0xFFFFFFFF),
    glassRimBase: Color(0x00000000),
    glassSheen: 0.055,
    glassInnerShadow: 0.12,
    glassTintScale: 1.0,
    onGlassPrimary: Color(0xFFFFFFFF),
    onGlassSecondary: Color(0xB3FFFFFF),
    cardSurface: Color(0x0EFFFFFF),
    cardBorder: Color(0x1FFFFFFF),
    shadowSoft: Color(0x4D000000),
    shadowStrong: Color(0x70000000),
    ambientGlowA: Color(0xFF8E2A46),
    ambientGlowB: Color(0xFF46307A),
    ambientGlowC: Color(0xFF14555E),
    ambientVignette: Color(0xCC050409),
  );

  /// AMOLED 纯黑：背景与基础表面为纯黑，只保留必要的文字对比与描边。
  static const AppColors darkAmoled = AppColors(
    background: Color(0xFF000000),
    backgroundTop: Color(0xFF000000),
    surface: Color(0xFF000000),
    surfaceHigh: Color(0xFF111114),
    accent: Color(0xFFFF5C7D),
    accentSoft: Color(0xFFFF8FA6),
    warm: Color(0xFFFFB870),
    cool: Color(0xFF8FD6FF),
    onAccent: Color(0xFF20060D),
    textPrimary: Color(0xFFF4EFE8),
    textSecondary: Color(0xFFAFA6A0),
    textTertiary: Color(0xFF8A827D),
    glassTint: Color(0xFFF6F0FF),
    glassEdge: Color(0xFFFFFFFF),
    glassRimBase: Color(0x00000000),
    glassSheen: 0.055,
    glassInnerShadow: 0.12,
    glassTintScale: 1.0,
    onGlassPrimary: Color(0xFFFFFFFF),
    onGlassSecondary: Color(0xB3FFFFFF),
    cardSurface: Color(0x0EFFFFFF),
    cardBorder: Color(0x1FFFFFFF),
    shadowSoft: Color(0x66000000),
    shadowStrong: Color(0x99000000),
    ambientGlowA: Color(0xFF000000),
    ambientGlowB: Color(0xFF000000),
    ambientGlowC: Color(0xFF000000),
    ambientVignette: Color(0xFF000000),
  );

  /// 把系统 Material You 取色叠到当前基础配色上。
  AppColors withDynamicPalette(DynamicPalette palette, {required bool isDark}) {
    Color adjust(Color color, double amount) {
      return isDark ? color : Color.lerp(color, const Color(0xFF000000), amount)!;
    }

    final accent = adjust(palette.primary, 0.35);
    final onAccent = accent.computeLuminance() > 0.45
        ? const Color(0xFF181216)
        : const Color(0xFFFFFFFF);
    return copyWith(
      accent: accent,
      accentSoft: adjust(palette.primarySoft, 0.45),
      warm: adjust(palette.warm, 0.35),
      cool: adjust(palette.cool, 0.35),
      onAccent: onAccent,
    );
  }

  static const AppColors light = AppColors(
    background: Color(0xFFF7F4F1),
    backgroundTop: Color(0xFFFFFFFF),
    surface: Color(0xFFFFFFFF),
    surfaceHigh: Color(0xFFF2ECE7),
    accent: Color(0xFFC92E56),
    accentSoft: Color(0xFFB02048),
    warm: Color(0xFFB45F16),
    cool: Color(0xFF1C728C),
    onAccent: Color(0xFFFFFFFF),
    textPrimary: Color(0xFF191419),
    textSecondary: Color(0xFF5C5459),
    textTertiary: Color(0xFF746C70),
    glassTint: Color(0xFFFFFFFF),
    glassEdge: Color(0xFFFFFFFF),
    glassRimBase: Color(0x1F191419),
    glassSheen: 0.16,
    glassInnerShadow: 0.06,
    glassTintScale: 2.4,
    onGlassPrimary: Color(0xFF191419),
    onGlassSecondary: Color(0x9E191419),
    cardSurface: Color(0x0A191419),
    cardBorder: Color(0x12191419),
    shadowSoft: Color(0x1F000000),
    shadowStrong: Color(0x33000000),
    ambientGlowA: Color(0xFFF3C1CC),
    ambientGlowB: Color(0xFFDCD0F0),
    ambientGlowC: Color(0xFFC5E3EE),
    ambientVignette: Color(0xE6F7F2EC),
  );

  /// 当前主题的 token；没挂 ThemeExtension 时退回深色，保证不崩。
  static AppColors of(BuildContext context) {
    return Theme.of(context).extension<AppColors>() ?? dark;
  }

  @override
  AppColors copyWith({
    Color? background,
    Color? backgroundTop,
    Color? surface,
    Color? surfaceHigh,
    Color? accent,
    Color? accentSoft,
    Color? warm,
    Color? cool,
    Color? onAccent,
    Color? textPrimary,
    Color? textSecondary,
    Color? textTertiary,
    Color? glassTint,
    Color? glassEdge,
    Color? glassRimBase,
    double? glassSheen,
    double? glassInnerShadow,
    double? glassTintScale,
    Color? onGlassPrimary,
    Color? onGlassSecondary,
    Color? cardSurface,
    Color? cardBorder,
    Color? shadowSoft,
    Color? shadowStrong,
    Color? ambientGlowA,
    Color? ambientGlowB,
    Color? ambientGlowC,
    Color? ambientVignette,
  }) {
    return AppColors(
      background: background ?? this.background,
      backgroundTop: backgroundTop ?? this.backgroundTop,
      surface: surface ?? this.surface,
      surfaceHigh: surfaceHigh ?? this.surfaceHigh,
      accent: accent ?? this.accent,
      accentSoft: accentSoft ?? this.accentSoft,
      warm: warm ?? this.warm,
      cool: cool ?? this.cool,
      onAccent: onAccent ?? this.onAccent,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textTertiary: textTertiary ?? this.textTertiary,
      glassTint: glassTint ?? this.glassTint,
      glassEdge: glassEdge ?? this.glassEdge,
      glassRimBase: glassRimBase ?? this.glassRimBase,
      glassSheen: glassSheen ?? this.glassSheen,
      glassInnerShadow: glassInnerShadow ?? this.glassInnerShadow,
      glassTintScale: glassTintScale ?? this.glassTintScale,
      onGlassPrimary: onGlassPrimary ?? this.onGlassPrimary,
      onGlassSecondary: onGlassSecondary ?? this.onGlassSecondary,
      cardSurface: cardSurface ?? this.cardSurface,
      cardBorder: cardBorder ?? this.cardBorder,
      shadowSoft: shadowSoft ?? this.shadowSoft,
      shadowStrong: shadowStrong ?? this.shadowStrong,
      ambientGlowA: ambientGlowA ?? this.ambientGlowA,
      ambientGlowB: ambientGlowB ?? this.ambientGlowB,
      ambientGlowC: ambientGlowC ?? this.ambientGlowC,
      ambientVignette: ambientVignette ?? this.ambientVignette,
    );
  }

  @override
  AppColors lerp(covariant AppColors? other, double t) {
    if (other == null) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t) ?? a;
    double mixD(double a, double b) => a + (b - a) * t;
    return AppColors(
      background: mix(background, other.background),
      backgroundTop: mix(backgroundTop, other.backgroundTop),
      surface: mix(surface, other.surface),
      surfaceHigh: mix(surfaceHigh, other.surfaceHigh),
      accent: mix(accent, other.accent),
      accentSoft: mix(accentSoft, other.accentSoft),
      warm: mix(warm, other.warm),
      cool: mix(cool, other.cool),
      onAccent: mix(onAccent, other.onAccent),
      textPrimary: mix(textPrimary, other.textPrimary),
      textSecondary: mix(textSecondary, other.textSecondary),
      textTertiary: mix(textTertiary, other.textTertiary),
      glassTint: mix(glassTint, other.glassTint),
      glassEdge: mix(glassEdge, other.glassEdge),
      glassRimBase: mix(glassRimBase, other.glassRimBase),
      glassSheen: mixD(glassSheen, other.glassSheen),
      glassInnerShadow: mixD(glassInnerShadow, other.glassInnerShadow),
      glassTintScale: mixD(glassTintScale, other.glassTintScale),
      onGlassPrimary: mix(onGlassPrimary, other.onGlassPrimary),
      onGlassSecondary: mix(onGlassSecondary, other.onGlassSecondary),
      cardSurface: mix(cardSurface, other.cardSurface),
      cardBorder: mix(cardBorder, other.cardBorder),
      shadowSoft: mix(shadowSoft, other.shadowSoft),
      shadowStrong: mix(shadowStrong, other.shadowStrong),
      ambientGlowA: mix(ambientGlowA, other.ambientGlowA),
      ambientGlowB: mix(ambientGlowB, other.ambientGlowB),
      ambientGlowC: mix(ambientGlowC, other.ambientGlowC),
      ambientVignette: mix(ambientVignette, other.ambientVignette),
    );
  }
}

extension AppColorsContext on BuildContext {
  AppColors get colors => AppColors.of(this);
}
