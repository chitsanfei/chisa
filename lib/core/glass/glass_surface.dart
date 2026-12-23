import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../theme/app_colors.dart';
import 'glass_program.dart';
import 'glass_rim_painter.dart';
import 'glass_settings.dart';
import 'glass_tokens.dart';

/// 液态玻璃的基础容器。
///
/// 优先级：
///   1. Impeller 可用 → BackdropFilter(blur) + ImageFilter.shader 做折射 / 色散 / 高光；
///   2. 否则 → 高斯模糊 + tint + 渐变描边（web / 老设备）；
///   3. reduceTransparency → 实色 + 描边，不做任何 backdrop 采样。
///
/// 性能约束：同屏最多 2 个 backdrop 层，内容层不要用 backdrop。
class GlassSurface extends ConsumerWidget {
  const GlassSurface({
    super.key,
    this.material = GlassMaterial.regular,
    this.radius = 24,
    this.padding,
    this.tint,
    this.child,
    this.elevation = 1,
    this.backdrop = true,
  });

  final GlassMaterial material;
  final double radius;
  final EdgeInsetsGeometry? padding;
  final Color? tint;
  final Widget? child;

  /// 0 = 无阴影，1 = 悬浮，2 = 弹层。
  final int elevation;

  /// 关闭后只保留半透明 tint（用于内容层里的小控件）。
  final bool backdrop;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(glassSettingsProvider);
    final tokens = GlassTokens.resolve(
      material,
      settings.preset,
      blurSigma: settings.blurSigma,
      refraction: settings.refraction,
    );
    final reduce = settings.reduceTransparency;
    final useBackdrop = backdrop && !reduce;
    final useShader = useBackdrop && GlassProgram.supportsShaderFilter;
    final colors = AppColors.of(context);
    final tintColor = tint ?? colors.glassTint;
    final shape = BorderRadius.circular(radius);

    final shadows = switch (elevation) {
      0 => const <BoxShadow>[],
      1 => [
        BoxShadow(
          color: colors.shadowSoft,
          blurRadius: 24,
          offset: const Offset(0, 10),
          spreadRadius: -6,
        ),
      ],
      _ => [
        BoxShadow(
          color: colors.shadowStrong,
          blurRadius: 44,
          offset: const Offset(0, 20),
          spreadRadius: -10,
        ),
      ],
    };

    final content = Padding(padding: padding ?? EdgeInsets.zero, child: child);

    return DecoratedBox(
      decoration: BoxDecoration(borderRadius: shape, boxShadow: shadows),
      child: ClipRRect(
        borderRadius: shape,
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            if (useBackdrop)
              Positioned.fill(
                child: _GlassBackdrop(
                  tokens: tokens,
                  tint: tintColor,
                  tintScale: colors.glassTintScale,
                  radius: radius,
                  useShader: useShader,
                ),
              )
            else
              Positioned.fill(
                child: ColoredBox(
                  color: _solidColor(context, tintColor, colors.glassTintScale),
                ),
              ),
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        colors.glassEdge.withValues(
                          alpha: colors.glassSheen * tokens.rimIntensity,
                        ),
                        colors.glassEdge.withValues(alpha: 0.008),
                        tintColor.withValues(
                          alpha:
                              (tokens.tintAlpha * colors.glassTintScale * 0.35)
                                  .clamp(0.0, 0.75),
                        ),
                      ],
                      stops: const [0, 0.42, 1],
                    ),
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [
                        Colors.black.withValues(alpha: colors.glassInnerShadow),
                        Colors.transparent,
                      ],
                      stops: const [0.0, 0.45],
                    ),
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: GlassRimPainter(
                    borderRadius: shape,
                    intensity: tokens.rimIntensity,
                    highlight: colors.glassEdge,
                    base: colors.glassRimBase,
                  ),
                ),
              ),
            ),
            content,
          ],
        ),
      ),
    );
  }

  Color _solidColor(BuildContext context, Color tint, double tintScale) {
    final base = Theme.of(context).colorScheme.surface;
    final tinted = Color.alphaBlend(
      tint.withValues(alpha: (0.10 * tintScale).clamp(0.0, 0.75)),
      base.withValues(alpha: 0.94),
    );
    return tinted;
  }
}

class _GlassBackdrop extends StatelessWidget {
  const _GlassBackdrop({
    required this.tokens,
    required this.tint,
    required this.tintScale,
    required this.radius,
    required this.useShader,
  });

  final GlassTokens tokens;
  final Color tint;
  final double tintScale;
  final double radius;
  final bool useShader;

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    ui.ImageFilter filter;

    ui.ImageFilter? shaderFilter;
    if (useShader) {
      shaderFilter = _buildShaderFilter(dpr);
    }

    filter =
        shaderFilter ??
        ui.ImageFilter.blur(
          sigmaX: tokens.blurSigma,
          sigmaY: tokens.blurSigma,
          tileMode: ui.TileMode.clamp,
        );

    return BackdropFilter(filter: filter, child: const SizedBox.expand());
  }

  ui.ImageFilter? _buildShaderFilter(double dpr) {
    final shader = GlassProgram.createShader();
    if (shader == null) return null;

    final tintColor = tint.withValues(
      alpha: (tokens.tintAlpha * tintScale).clamp(0.0, 0.75),
    );

    // 前两个 float 由引擎写入纹理尺寸，所以从下标 2 开始。
    var i = 2;
    shader.setFloat(i++, tintColor.r);
    shader.setFloat(i++, tintColor.g);
    shader.setFloat(i++, tintColor.b);
    shader.setFloat(i++, tintColor.a);
    shader.setFloat(i++, radius * dpr);
    shader.setFloat(i++, tokens.refraction * dpr);
    shader.setFloat(i++, tokens.dispersion * dpr);
    shader.setFloat(i++, tokens.rimWidth * dpr);
    shader.setFloat(i++, tokens.rimIntensity);
    shader.setFloat(i++, tokens.sheen);
    shader.setFloat(i++, 0.0); // u_light
    shader.setFloat(i++, tokens.grain);
    shader.setFloat(i++, tokens.saturation);

    try {
      return ui.ImageFilter.compose(
        outer: ui.ImageFilter.shader(
          shader,
          filterQuality: ui.FilterQuality.medium,
        ),
        inner: ui.ImageFilter.blur(
          sigmaX: tokens.blurSigma,
          sigmaY: tokens.blurSigma,
          tileMode: ui.TileMode.clamp,
        ),
      );
    } catch (_) {
      return null;
    }
  }
}
