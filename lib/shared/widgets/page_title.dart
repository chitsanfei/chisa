import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import 'circle_icon_button.dart';

/// 一级页面标题：直接沿用主题的 `headlineMedium`。
///
/// 不再给每个页面手写 34px / w800 / -0.8 字距的「海报标题」，让三种语言在
/// 系统字号、粗细和行高下保持原生排版；字号放大时只做单行省略，不挤爆布局。
class PageTitle extends StatelessWidget {
  const PageTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.headlineMedium
        ?.copyWith(height: 1.15);
    return Semantics(
      header: true,
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: style,
      ),
    );
  }
}

/// 二级页统一头部：圆形返回 + 原生标题层次 + 一行说明。
class SubpageHeader extends StatelessWidget {
  const SubpageHeader({
    super.key,
    required this.title,
    required this.subtitle,
    required this.onBack,
    this.backSemanticLabel,
  });

  final String title;
  final String subtitle;
  final VoidCallback onBack;
  final String? backSemanticLabel;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final theme = Theme.of(context);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CircleIconButton(
          icon: Icons.arrow_back_rounded,
          semanticLabel: backSemanticLabel ?? title,
          onTap: onBack,
          size: 40,
          background: colors.cardSurface,
          border: colors.cardBorder,
          foreground: colors.textPrimary,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleLarge?.copyWith(
                    height: 1.2,
                    letterSpacing: 0,
                  ),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11.5, color: colors.textTertiary),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// 壳层外的二级页面底部留白：内容可滚动到系统底部安全区之上。
double subpageBottomPadding(BuildContext context) {
  return 24 + MediaQuery.paddingOf(context).bottom;
}
