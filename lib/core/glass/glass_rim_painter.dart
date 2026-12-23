import 'package:material_ui/material_ui.dart';

/// 玻璃的 L3 边缘高光：一圈渐变描边 + 顶部一道更细的镜面光。
///
/// shader 不可用时（如 web），这一层就是玻璃「像玻璃」的主要来源。
class GlassRimPainter extends CustomPainter {
  const GlassRimPainter({
    required this.borderRadius,
    required this.intensity,
    required this.highlight,
    required this.base,
    this.strokeWidth = 0.9,
  });

  final BorderRadius borderRadius;
  final double intensity;
  final Color highlight;

  /// 浅色主题下的一圈淡深色描边，给白玻璃定界；深色主题传透明。
  final Color base;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    final k = intensity.clamp(0.0, 1.4);

    final rrect = borderRadius.toRRect(rect).deflate(strokeWidth / 2);
    canvas.drawRRect(
      rrect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..color = base,
    );
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          highlight.withValues(alpha: 0.42 * k),
          highlight.withValues(alpha: 0.05),
          highlight.withValues(alpha: 0.20 * k),
        ],
        stops: const [0.0, 0.55, 1.0],
      ).createShader(rect);
    canvas.drawRRect(rrect, stroke);

    // 顶部内侧的镜面高光，向下淡出。
    final inner = borderRadius
        .toRRect(rect.deflate(strokeWidth + 1.2))
        .deflate(0.35);
    final highlightPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.7
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.center,
        colors: [
          highlight.withValues(alpha: 0.30 * k),
          highlight.withValues(alpha: 0),
        ],
      ).createShader(rect);
    canvas.drawRRect(inner, highlightPaint);
  }

  @override
  bool shouldRepaint(GlassRimPainter oldDelegate) {
    return oldDelegate.borderRadius != borderRadius ||
        oldDelegate.intensity != intensity ||
        oldDelegate.highlight != highlight ||
        oldDelegate.base != base ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}
