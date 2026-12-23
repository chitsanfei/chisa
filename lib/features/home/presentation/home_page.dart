import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/home_widget/home_widget_snapshot.dart';
import '../../../core/home_widget/home_widget_sync.dart';
import '../../../core/i18n/app_strings.dart';
import '../../../core/notifications/tag_alerts.dart';
import '../../../core/observability/error_reporter.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/cover_preloader.dart';
import '../../../data/providers/history_providers.dart';
import '../../../data/providers/home_providers.dart';
import '../../../domain/entities/film.dart';
import '../../../domain/entities/home_feed.dart';
import '../../../shared/hanime_error_copy.dart';
import '../../../shared/widgets/glass_pill.dart';
import '../../../shared/widgets/hanime_error_action_button.dart';
import '../../../shared/widgets/section_lane.dart';
import '../../../shared/widgets/skeleton.dart';
import '../../cloudflare/cloudflare_verifier.dart';
import '../../discover/application/discover_search_notifier.dart';
import 'widgets/glass_top_bar.dart';
import 'widgets/hero_banner.dart';

class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  final ScrollController _scrollController = ScrollController();
  HomeFeed? _lastPreloadedFeed;
  HomeFeed? _lastWidgetFeed;

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  /// 首屏数据到达后按宽度桶预热头图与前两条泳道的封面，滚动时直接命中缓存。
  void _preloadCovers(HomeFeed data) {
    if (identical(_lastPreloadedFeed, data)) return;
    _lastPreloadedFeed = data;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final preloader = ref.read(coverPreloaderProvider);
      final screenWidth = MediaQuery.sizeOf(context).width;
      preloader.preloadFilms(
        context,
        [data.featured],
        logicalWidth: (screenWidth - 32).clamp(120, 1920).toDouble(),
        limit: 1,
      );
      for (final section in data.sections.take(2)) {
        final wide = section.kind == HomeSectionKind.continueWatching;
        preloader.preloadFilms(
          context,
          section.films,
          logicalWidth: wide ? 238 : 132,
          limit: 4,
        );
      }
    });
  }

  /// 将首页普通泳道的最新影片写入桌面小组件的「最近更新」。
  void _syncHomeWidget(HomeFeed data) {
    if (identical(_lastWidgetFeed, data)) return;
    _lastWidgetFeed = data;
    unawaited(
      ref
          .read(homeWidgetServiceProvider)
          .sync(recentFilms: recentFilmsFromFeed(data))
          .catchError((_) {}),
    );
  }

  void _openTag(String tag) {
    ref.read(discoverSearchProvider.notifier).updateKeyword(tag);
    context.go('/discover');
  }

  /// 继续观看：把历史里的精确进度带进播放页，避免再从 0 开始。
  void _resumeFilm(Film film) {
    final position = ref.read(resumePositionProvider(film.id));
    final query = position == null ? '' : '?t=${position.inSeconds}';
    context.push('/watch/${film.id}/play$query');
  }

  @override
  Widget build(BuildContext context) {
    final feed = ref.watch(homeFeedWithHistoryProvider);
    final tags = ref.watch(homeTagRoamingProvider);
    final topInset = MediaQuery.paddingOf(context).top;

    // 首页每次拿到新 feed 都检查订阅标签；已见集合保证同一条只通知一次。
    void scanFeed(HomeFeed data) {
      unawaited(
        ref.read(tagAlertServiceProvider).scan([
          data.featured,
          for (final section in data.sections) ...section.films,
        ]),
      );
    }

    ref.listen<AsyncValue<HomeFeed>>(homeFeedWithHistoryProvider, (_, next) {
      final data = next.asData?.value;
      if (data != null) {
        scanFeed(data);
        _preloadCovers(data);
        _syncHomeWidget(data);
      }
    });
    final initial = feed.asData?.value;
    if (initial != null) {
      scanFeed(initial);
      _preloadCovers(initial);
      _syncHomeWidget(initial);
    }

    return Stack(
      children: [
        feed.when(
          data: (data) => _HomeContent(
            feed: data,
            controller: _scrollController,
            topInset: topInset,
            tags: tags,
            onFilmTap: (film) => context.push('/watch/${film.id}'),
            onContinueTap: _resumeFilm,
            onTagTap: _openTag,
            onPlay: () {
              final resume = ref.read(resumePositionProvider(data.featured.id));
              final query = resume == null ? '' : '?t=${resume.inSeconds}';
              context.push('/watch/${data.featured.id}/play$query');
            },
            onRefresh: () async {
              ref.invalidate(homeFeedProvider);
              try {
                await ref.read(homeFeedWithHistoryProvider.future);
              } catch (_) {
                // 错误交给 provider 的 error 态展示，刷新指示器正常收起。
              }
            },
          ),
          loading: () => _HomeLoading(topInset: topInset),
          error: (error, stack) {
            final copy = hanimeErrorCopy(error);
            return _HomeError(
              topInset: topInset,
              copy: copy,
              onRetry: () => ref.invalidate(homeFeedProvider),
              onVerify: copy.action == HanimeErrorAction.verify
                  ? () async {
                      await ref
                          .read(cloudflareVerifierProvider)
                          .requestVerification();
                      ref.invalidate(homeFeedProvider);
                    }
                  : null,
              onViewCached: copy.action == HanimeErrorAction.cached
                  ? () => context.go('/library')
                  : null,
              onReport: copy.action == HanimeErrorAction.report
                  ? () {
                      unawaited(
                        AppErrorReporter.instance.report(
                          error,
                          stack,
                          category: ErrorCategory.parse,
                          context: {'screen': 'home', 'action': 'user'},
                        ),
                      );
                      ScaffoldMessenger.of(
                        context,
                      ).showSnackBar(const SnackBar(content: Text('已上报，感谢反馈')));
                    }
                  : null,
            );
          },
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: SafeArea(
            bottom: false,
            child: ListenableBuilder(
              listenable: _scrollController,
              builder: (context, _) {
                final offset = _scrollController.hasClients
                    ? _scrollController.offset
                    : 0.0;
                final compression = (offset / 140).clamp(0.0, 1.0).toDouble();
                return Padding(
                  padding: const EdgeInsets.fromLTRB(14, 6, 14, 0),
                  child: GlassTopBar(
                    compression: compression,
                    onSearch: () => context.go('/discover'),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _HomeContent extends StatelessWidget {
  const _HomeContent({
    required this.feed,
    required this.controller,
    required this.topInset,
    required this.tags,
    required this.onFilmTap,
    required this.onContinueTap,
    required this.onTagTap,
    required this.onPlay,
    required this.onRefresh,
  });

  final HomeFeed feed;
  final ScrollController controller;
  final double topInset;
  final List<String> tags;
  final ValueChanged<Film> onFilmTap;
  final ValueChanged<Film> onContinueTap;
  final ValueChanged<String> onTagTap;
  final VoidCallback onPlay;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final strings = AppStrings.of(context);

    return RefreshIndicator(
      onRefresh: onRefresh,
      color: colors.accent,
      backgroundColor: colors.surfaceHigh,
      child: CustomScrollView(
        controller: controller,
        scrollCacheExtent: const ScrollCacheExtent.pixels(600),
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        slivers: [
          SliverToBoxAdapter(child: SizedBox(height: topInset + 86)),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: HeroBanner(film: feed.featured, onPlay: onPlay),
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 30)),
          for (final section in feed.sections)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 28),
                child: SectionLane(
                  section: section,
                  onFilmTap: onFilmTap,
                  onContinueTap: onContinueTap,
                ),
              ),
            ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: colors.accent.withValues(alpha: 0.9),
                        ),
                      ),
                      const SizedBox(width: 9),
                      Text(
                        strings.tagRoaming,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.2,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final tag in tags)
                        GlassPill(label: tag, onTap: () => onTagTap(tag)),
                    ],
                  ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: SizedBox(height: 120 + MediaQuery.paddingOf(context).bottom),
          ),
        ],
      ),
    );
  }
}

class _HomeLoading extends StatelessWidget {
  const _HomeLoading({required this.topInset});

  final double topInset;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: EdgeInsets.only(top: topInset + 86, bottom: 120),
      physics: const NeverScrollableScrollPhysics(),
      children: [
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16),
          child: SkeletonBox(height: 404, radius: 30, opacity: 0.05),
        ),
        const SizedBox(height: 30),
        for (var lane = 0; lane < 2; lane++) ...[
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: SkeletonBox(width: 132, height: 17, radius: 8),
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 226,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              physics: const NeverScrollableScrollPhysics(),
              itemCount: 4,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (context, index) => const SkeletonPoster(width: 132),
            ),
          ),
          const SizedBox(height: 28),
        ],
      ],
    );
  }
}

class _HomeError extends StatelessWidget {
  const _HomeError({
    required this.topInset,
    required this.copy,
    required this.onRetry,
    this.onVerify,
    this.onViewCached,
    this.onReport,
  });

  final double topInset;
  final HanimeErrorCopy copy;
  final VoidCallback onRetry;
  final VoidCallback? onVerify;
  final VoidCallback? onViewCached;
  final VoidCallback? onReport;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Padding(
      padding: EdgeInsets.only(top: topInset + 160),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_rounded, size: 32, color: colors.textTertiary),
            const SizedBox(height: 12),
            Text(
              copy.message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                height: 1.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (copy.hint != null) ...[
              const SizedBox(height: 4),
              Text(
                copy.hint!,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 10.5, color: colors.textTertiary),
              ),
            ],
            const SizedBox(height: 12),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextButton(onPressed: onRetry, child: const Text('重试')),
                HanimeErrorActionButton(
                  copy: copy,
                  onVerify: onVerify,
                  onViewCached: onViewCached,
                  onReport: onReport,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
