import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../core/glass/glass_surface.dart';
import '../../core/glass/glass_tokens.dart';
import '../../core/i18n/app_strings.dart';
import '../../core/motion/app_motion.dart';
import '../../core/theme/app_colors.dart';

/// 悬浮导航胶囊自身高度：内边距 6×2 + 内容 56。
const double kGlassNavBarHeight = 68;

/// 导航条距离屏幕底边的最小安全间距。
const double kGlassNavBarBottomGap = 10;

/// 悬浮导航（含底部安全区与呼吸间距）会占用的高度。
///
/// Tab 页面的内容区按这个高度让位，列表底部不会再被玻璃胶囊压住；
/// 下载进度横幅也用它定位在导航条上方。
double glassNavBarClearance(BuildContext context) {
  final bottomInset = MediaQuery.paddingOf(context).bottom;
  final safeBottom = bottomInset > kGlassNavBarBottomGap
      ? bottomInset
      : kGlassNavBarBottomGap;
  return kGlassNavBarHeight + safeBottom + 8;
}

/// 底部悬浮玻璃胶囊导航。整条只做一次 backdrop。
class GlassNavBar extends StatelessWidget {
  const GlassNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  final int currentIndex;
  final ValueChanged<int> onTap;

  static const List<({IconData filled, IconData outlined})> _icons = [
    (filled: Icons.home_rounded, outlined: Icons.home_outlined),
    (filled: Icons.explore_rounded, outlined: Icons.explore_outlined),
    (filled: Icons.favorite_rounded, outlined: Icons.favorite_outline_rounded),
    (filled: Icons.person_rounded, outlined: Icons.person_outline_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final strings = AppStrings.of(context);
    final labels = [
      strings.homeTab,
      strings.discoverTab,
      strings.libraryTab,
      strings.profileTab,
    ];
    final items = [
      for (var i = 0; i < _icons.length; i++)
        (
          filled: _icons[i].filled,
          outlined: _icons[i].outlined,
          label: labels[i],
        ),
    ];

    return GlassSurface(
      material: GlassMaterial.thick,
      radius: 32,
      padding: const EdgeInsets.all(6),
      child: SizedBox(
        height: 56,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final itemWidth = constraints.maxWidth / items.length;
            return Stack(
              children: [
                AnimatedPositioned(
                  duration: AppMotion.of(context, AppMotion.emphasized),
                  curve: AppMotion.spring,
                  left: itemWidth * currentIndex,
                  top: 2,
                  bottom: 2,
                  width: itemWidth,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(26),
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          colors.accent.withValues(alpha: 0.30),
                          colors.accent.withValues(alpha: 0.10),
                        ],
                      ),
                      border: Border.all(
                        color: colors.accent.withValues(alpha: 0.24),
                      ),
                    ),
                  ),
                ),
                Row(
                  children: [
                    for (var i = 0; i < items.length; i++)
                      Expanded(
                        child: _NavButton(
                          item: items[i],
                          selected: i == currentIndex,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            onTap(i);
                          },
                        ),
                      ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final ({IconData filled, IconData outlined, String label}) item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final color = selected ? colors.textPrimary : colors.onGlassSecondary;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AnimatedScale(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut,
            scale: selected ? 1.0 : 0.94,
            child: Icon(
              selected ? item.filled : item.outlined,
              size: 21,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            item.label,
            style: TextStyle(
              fontSize: 10,
              height: 1.0,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
