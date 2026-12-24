import 'package:material_ui/material_ui.dart';

import '../../../../core/i18n/app_strings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../domain/entities/watch_stats.dart';

/// 可分享的观影卡片：本周总时长、每日柱状图与类型占比。
///
/// 卡片内部固定字号（不随系统字号缩放），既保证分享图片版式稳定，
/// 也避免在页面上作为预览时因大字号溢出。
class WatchCard extends StatelessWidget {
  const WatchCard({super.key, required this.snapshot});

  final WatchStatsSnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final strings = AppStrings.of(context);
    final media = MediaQuery.maybeOf(context);
    final content = _buildContent(context, colors, strings);

    return MediaQuery(
      data: (media ?? const MediaQueryData()).copyWith(
        textScaler: TextScaler.noScaling,
      ),
      child: AspectRatio(
        aspectRatio: 4 / 5,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color.lerp(colors.backgroundTop, colors.accent, 0.22)!,
                colors.backgroundTop,
                colors.background,
              ],
            ),
            border: Border.all(
              color: colors.accent.withValues(alpha: 0.28),
              width: 1,
            ),
            boxShadow: [
              BoxShadow(
                color: colors.shadowStrong,
                blurRadius: 28,
                offset: const Offset(0, 14),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(27),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Positioned(
                  right: -70,
                  top: -70,
                  child: Container(
                    width: 220,
                    height: 220,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          colors.accent.withValues(alpha: 0.34),
                          colors.accent.withValues(alpha: 0),
                        ],
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: -60,
                  bottom: -80,
                  child: Container(
                    width: 200,
                    height: 200,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          colors.cool.withValues(alpha: 0.18),
                          colors.cool.withValues(alpha: 0),
                        ],
                      ),
                    ),
                  ),
                ),
                content,
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildContent(
    BuildContext context,
    AppColors colors,
    AppStrings strings,
  ) {
    final rangeLabel = _rangeLabel(snapshot.weekStart);
    final maxDay = snapshot.maxDaySeconds;
    final categories = snapshot.categories.take(3).toList();

    return Padding(
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'chisa',
                style: TextStyle(
                  color: colors.textPrimary,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: colors.accent.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: colors.accent.withValues(alpha: 0.32),
                  ),
                ),
                child: Text(
                  strings.watchStatsCardCaption,
                  style: TextStyle(
                    color: colors.accentSoft,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            rangeLabel,
            style: TextStyle(
              color: colors.textTertiary,
              fontSize: 11,
              letterSpacing: 0.4,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            strings.watchStatsWeekLabel,
            style: TextStyle(color: colors.textSecondary, fontSize: 11.5),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              strings.watchStatsDuration(snapshot.weekSeconds),
              style: TextStyle(
                color: colors.textPrimary,
                fontSize: 30,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.6,
              ),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 40,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final day in snapshot.days)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2.5),
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        child: FractionallySizedBox(
                          heightFactor: maxDay <= 0
                              ? 0.08
                              : (day.seconds / maxDay)
                                    .clamp(0.08, 1.0)
                                    .toDouble(),
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(4),
                              gradient: maxDay <= 0 || day.seconds <= 0
                                  ? null
                                  : LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: [
                                        colors.accentSoft,
                                        colors.accent,
                                      ],
                                    ),
                              color: maxDay <= 0 || day.seconds <= 0
                                  ? colors.cardBorder
                                  : null,
                            ),
                            child: const SizedBox.expand(),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Container(height: 1, color: colors.cardBorder),
          const SizedBox(height: 12),
          Expanded(
            child: categories.isEmpty
                ? Align(
                    alignment: Alignment.topLeft,
                    child: Text(
                      strings.watchStatsEmptyHint,
                      style: TextStyle(
                        color: colors.textTertiary,
                        fontSize: 11,
                        height: 1.4,
                      ),
                    ),
                  )
                : Column(
                    children: [
                      for (var i = 0; i < categories.length; i++)
                        Padding(
                          padding: EdgeInsets.only(
                            bottom: i == categories.length - 1 ? 0 : 9,
                          ),
                          child: _CategoryBar(
                            stat: categories[i],
                            totalSeconds: snapshot.weekSeconds,
                            color: _barColor(colors, i),
                            strings: strings,
                          ),
                        ),
                    ],
                  ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(
                Icons.bar_chart_rounded,
                size: 13,
                color: colors.textTertiary,
              ),
              const SizedBox(width: 4),
              Text(
                'chisa · ${snapshot.weekStart.year}',
                style: TextStyle(
                  color: colors.textTertiary,
                  fontSize: 10,
                  letterSpacing: 0.3,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static Color _barColor(AppColors colors, int index) {
    return switch (index) {
      0 => colors.accent,
      1 => colors.warm,
      _ => colors.cool,
    };
  }
}

class _CategoryBar extends StatelessWidget {
  const _CategoryBar({
    required this.stat,
    required this.totalSeconds,
    required this.color,
    required this.strings,
  });

  final WatchCategoryStat stat;
  final int totalSeconds;
  final Color color;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final name = stat.name.isEmpty
        ? strings.watchStatsUncategorized
        : stat.name;
    final share = stat.shareOf(totalSeconds).clamp(0.0, 1.0).toDouble();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: colors.textPrimary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 6),
            Text(
              '${stat.percentOf(totalSeconds)}%',
              style: TextStyle(
                color: colors.textSecondary,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: share,
            minHeight: 5,
            backgroundColor: colors.cardBorder,
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }
}

String _rangeLabel(DateTime weekStart) {
  String two(int value) => value.toString().padLeft(2, '0');
  final end = DateTime(weekStart.year, weekStart.month, weekStart.day + 6);
  return '${two(weekStart.month)}.${two(weekStart.day)} – '
      '${two(end.month)}.${two(end.day)}';
}
