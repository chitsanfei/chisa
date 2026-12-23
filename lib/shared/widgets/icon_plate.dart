import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';

/// 顶栏 / 设置行左侧的小图标底座。
///
/// 默认是圆形；传 [borderRadius] 时变成圆角方形。颜色默认跟随玻璃 token。
class IconPlate extends StatelessWidget {
  const IconPlate({
    super.key,
    required this.icon,
    this.onTap,
    this.size = 34,
    this.iconSize,
    this.borderRadius,
    this.iconColor,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final double size;
  final double? iconSize;
  final BorderRadius? borderRadius;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final plate = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: borderRadius == null ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: borderRadius,
        color: colors.cardSurface,
        border: Border.all(color: colors.cardBorder),
      ),
      child: Icon(
        icon,
        size: iconSize ?? size * 0.5,
        color: iconColor ?? colors.onGlassPrimary.withValues(alpha: 0.82),
      ),
    );

    if (onTap == null) return plate;
    return GestureDetector(onTap: onTap, child: plate);
  }
}
