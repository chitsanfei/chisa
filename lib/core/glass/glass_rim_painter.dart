import 'package:material_ui/material_ui.dart';

/// 玻璃的 L3 边缘高光：只用**一圈**渐变描边。
///
/// 之前在上沿内侧又画了一道 0.7px 镜面光，和主描边叠成两条平行细线（双层
/// 边框）。现在把上沿高光合并进同一条渐变描边里，任何主题/缩放下都只有
/// 一条干净的玻璃边；shader 不可用时（如 web）这一层仍是玻璃轮廓的来源。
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
          highlight.withValues(alpha: 0.46 * k),
          highlight.withValues(alpha: 0.06),
          highlight.withValues(alpha: 0.20 * k),
        ],
        stops: const [0.0, 0.55, 1.0],
      ).createShader(rect);
    canvas.drawRRect(rrect, stroke);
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
