import 'package:material_ui/material_ui.dart';

import '../../core/motion/app_motion.dart';
import '../../core/theme/app_colors.dart';
import 'pressable.dart';

/// 内容层的小胶囊（标签、筛选项）。不做 backdrop，避免玻璃层超预算。
class GlassPill extends StatelessWidget {
  const GlassPill({
    super.key,
    required this.label,
    this.icon,
    this.selected = false,
    this.onTap,
  });

  final String label;
  final IconData? icon;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final background = selected
        ? colors.accent.withValues(alpha: 0.20)
        : colors.cardSurface;
    final border = selected
        ? colors.accent.withValues(alpha: 0.45)
        : colors.cardBorder;
    final foreground = selected ? colors.textPrimary : colors.onGlassSecondary;

    return Pressable(
      onTap: onTap,
      scale: 0.96,
      semanticLabel: selected ? '$label，已选中' : label,
      excludeChildSemantics: true,
      child: AnimatedContainer(
        duration: AppMotion.normalOf(context),
        curve: AppMotion.standard,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(
                icon,
                size: 14,
                color: selected ? colors.accentSoft : foreground,
              ),
              const SizedBox(width: 6),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                color: foreground,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
