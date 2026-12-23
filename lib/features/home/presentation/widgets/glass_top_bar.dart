import 'package:material_ui/material_ui.dart';

import '../../../../core/glass/glass_surface.dart';
import '../../../../core/i18n/app_strings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/icon_plate.dart';

/// 首页顶栏。随滚动压缩：62 → 50，文字与图标略微收缩。
class GlassTopBar extends StatelessWidget {
  const GlassTopBar({super.key, required this.compression, this.onSearch});

  /// 0 = 展开，1 = 压缩到底。
  final double compression;
  final VoidCallback? onSearch;

  @override
  Widget build(BuildContext context) {
    final t = compression.clamp(0.0, 1.0).toDouble();
    final height = 62 - 12 * t;
    final logoSize = 20 - 1.5 * t;
    final colors = context.colors;
    // 超大字号时收起副标题，把横向空间留给品牌名和两个按钮；
    // 否则 2x 下整行会横向溢出。
    final showSubtitle = MediaQuery.textScalerOf(context).scale(10.5) <= 18;

    return GlassSurface(
      radius: 26,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: height),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            children: [
              Text(
                'chisa',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: logoSize,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.4,
                  color: colors.textPrimary,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                width: 4,
                height: 4,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: colors.accent,
                ),
              ),
              if (showSubtitle) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: Opacity(
                    opacity: 1 - 0.7 * t,
                    child: Text(
                      AppStrings.of(context).homeTagline,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10.5,
                        letterSpacing: 1.0,
                        color: colors.textSecondary,
                      ),
                    ),
                  ),
                ),
              ] else
                const Spacer(),
              IconPlate(icon: Icons.search_rounded, onTap: onSearch),
              const SizedBox(width: 8),
              const IconPlate(icon: Icons.auto_awesome_rounded),
            ],
          ),
        ),
      ),
    );
  }
}
