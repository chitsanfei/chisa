import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/glass/glass_surface.dart';
import '../../../core/glass/glass_tokens.dart';
import '../../../core/i18n/app_strings.dart';
import '../../../core/share/watch_card_share.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/providers/watch_stats_providers.dart';
import '../../../domain/entities/watch_stats.dart';
import '../../../shared/widgets/ambient_background.dart';
import '../../../shared/widgets/circle_icon_button.dart';
import '../../../shared/widgets/pressable.dart';
import 'widgets/watch_card.dart';

/// 观看统计页：本周观看时长、类型分布与可分享观影卡片。
class WatchStatsPage extends ConsumerStatefulWidget {
  const WatchStatsPage({super.key});

  @override
  ConsumerState<WatchStatsPage> createState() => _WatchStatsPageState();
}

class _WatchStatsPageState extends ConsumerState<WatchStatsPage> {
  final GlobalKey _cardKey = GlobalKey();
  bool _sharing = false;

  Future<void> _share(WatchStatsSnapshot snapshot, AppStrings strings) async {
    if (_sharing || snapshot.isEmpty) return;
    setState(() => _sharing = true);
    try {
      Uint8List? bytes;
      try {
        final boundary = _cardKey.currentContext?.findRenderObject();
        if (boundary is RenderRepaintBoundary) {
          final image = await boundary.toImage(pixelRatio: 2.5);
          try {
            final byteData = await image.toByteData(
              format: ui.ImageByteFormat.png,
            );
            bytes = byteData?.buffer.asUint8List();
          } finally {
            image.dispose();
          }
        }
      } catch (_) {
        bytes = null;
      }
      if (!mounted || bytes == null || bytes.isEmpty) return;

      final topRaw = snapshot.categories.isEmpty
          ? ''
          : snapshot.categories.first.name;
      final topCategory = topRaw.isEmpty
          ? strings.watchStatsUncategorized
          : topRaw;
      final text = strings.watchStatsShareText(
        snapshot.weekSeconds,
        topCategory,
      );
      await ref
          .read(watchCardShareServiceProvider)
          .shareCard(pngBytes: bytes, text: text);
    } catch (_) {
      // 分享失败静默处理，不影响统计页继续浏览。
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final strings = AppStrings.of(context);
    final snapshot = ref.watch(watchStatsSnapshotProvider);

    return Scaffold(
      backgroundColor: colors.background,
      body: Stack(
        children: [
          const Positioned.fill(child: AmbientBackground()),
          SafeArea(
            bottom: false,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 36),
              physics: const BouncingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics(),
              ),
              children: [
                Row(
                  children: [
                    CircleIconButton(
                      icon: Icons.arrow_back_rounded,
                      semanticLabel: strings.watchStatsTitle,
                      onTap: () {
                        if (context.canPop()) {
                          context.pop();
                        } else {
                          context.go('/profile');
                        }
                      },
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
                          Text(
                            strings.watchStatsTitle,
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.2,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            strings.watchStatsHint,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: colors.textTertiary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                if (snapshot.isEmpty)
                  _EmptyStats(strings: strings)
                else ...[
                  _WeekSummary(snapshot: snapshot, strings: strings),
                  const SizedBox(height: 16),
                  _GenreBreakdown(snapshot: snapshot, strings: strings),
                  const SizedBox(height: 20),
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 380),
                      child: RepaintBoundary(
                        key: _cardKey,
                        child: WatchCard(snapshot: snapshot),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  _ShareButton(
                    enabled: !_sharing,
                    label: strings.watchStatsShare,
                    onTap: () => unawaited(_share(snapshot, strings)),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _WeekSummary extends StatelessWidget {
  const _WeekSummary({required this.snapshot, required this.strings});

  final WatchStatsSnapshot snapshot;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return GlassSurface(
      material: GlassMaterial.thin,
      backdrop: false,
      radius: 24,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.bar_chart_rounded,
                size: 16,
                color: colors.accentSoft,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  strings.watchStatsWeekLabel,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: colors.textSecondary,
                  ),
                ),
              ),
              Text(
                _weekRange(snapshot.weekStart),
                style: TextStyle(
                  fontSize: 10.5,
                  color: colors.textTertiary,
                  letterSpacing: 0.3,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              strings.watchStatsDuration(snapshot.weekSeconds),
              style: const TextStyle(
                fontSize: 34,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.8,
              ),
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 54,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final day in snapshot.days)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        child: FractionallySizedBox(
                          heightFactor: snapshot.maxDaySeconds <= 0
                              ? 0.1
                              : (day.seconds / snapshot.maxDaySeconds)
                                    .clamp(0.1, 1.0)
                                    .toDouble(),
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(5),
                              color: day.seconds > 0
                                  ? colors.accent
                                  : colors.cardBorder,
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
        ],
      ),
    );
  }
}

class _GenreBreakdown extends StatelessWidget {
  const _GenreBreakdown({required this.snapshot, required this.strings});

  final WatchStatsSnapshot snapshot;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final categories = snapshot.categories.take(6).toList();
    return GlassSurface(
      material: GlassMaterial.thin,
      backdrop: false,
      radius: 24,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.pie_chart_rounded, size: 16, color: colors.warm),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  strings.watchStatsGenreTitle,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < categories.length; i++)
            Padding(
              padding: EdgeInsets.only(
                bottom: i == categories.length - 1 ? 0 : 12,
              ),
              child: _GenreRow(
                stat: categories[i],
                totalSeconds: snapshot.weekSeconds,
                color: switch (i) {
                  0 => colors.accent,
                  1 => colors.warm,
                  2 => colors.cool,
                  _ => colors.accentSoft,
                },
                strings: strings,
              ),
            ),
        ],
      ),
    );
  }
}

class _GenreRow extends StatelessWidget {
  const _GenreRow({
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
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '${stat.percentOf(totalSeconds)}%',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: colors.textSecondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 5),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: share,
            minHeight: 6,
            backgroundColor: colors.cardBorder,
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }
}

class _EmptyStats extends StatelessWidget {
  const _EmptyStats({required this.strings});

  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return GlassSurface(
      material: GlassMaterial.thin,
      backdrop: false,
      radius: 24,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
      child: Column(
        children: [
          Icon(Icons.insights_rounded, size: 42, color: colors.accentSoft),
          const SizedBox(height: 12),
          Text(
            strings.watchStatsEmptyTitle,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            strings.watchStatsEmptyHint,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11.5,
              height: 1.45,
              color: colors.textTertiary,
            ),
          ),
        ],
      ),
    );
  }
}

class _ShareButton extends StatelessWidget {
  const _ShareButton({
    required this.enabled,
    required this.label,
    required this.onTap,
  });

  final bool enabled;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Pressable(
      key: const Key('share-watch-card'),
      onTap: enabled ? onTap : null,
      child: Opacity(
        opacity: enabled ? 1 : 0.55,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [colors.accent, colors.accentSoft],
            ),
            boxShadow: [
              BoxShadow(
                color: colors.accent.withValues(alpha: 0.28),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.ios_share_rounded, size: 18, color: colors.onAccent),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: colors.onAccent,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _weekRange(DateTime weekStart) {
  String two(int value) => value.toString().padLeft(2, '0');
  final end = DateTime(weekStart.year, weekStart.month, weekStart.day + 6);
  return '${two(weekStart.month)}.${two(weekStart.day)} – '
      '${two(end.month)}.${two(end.day)}';
}
