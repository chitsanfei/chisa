import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/observability/error_reporter.dart';
import '../../../core/settings/tag_subscriptions.dart';
import '../../../core/share/share_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/providers/content_providers.dart';
import '../../../data/providers/history_providers.dart';
import '../../../domain/entities/film_detail.dart';
import '../../../domain/entities/home_feed.dart';
import '../../../shared/hanime_error_copy.dart';
import '../../../shared/widgets/ambient_background.dart';
import '../../../shared/widgets/favorite_button.dart';
import '../../../shared/widgets/circle_icon_button.dart';
import '../../../shared/widgets/pressable.dart';
import '../../../shared/widgets/section_lane.dart';
import '../../cloudflare/cloudflare_verifier.dart';
import '../../discover/application/discover_search_notifier.dart';
import '../../downloads/presentation/download_button.dart';
import 'widgets/comment_section.dart';
import 'widgets/detail_media.dart';
import 'widgets/detail_states.dart';

class FilmDetailPage extends ConsumerWidget {
  const FilmDetailPage({super.key, required this.videoId});

  final String videoId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(filmDetailProvider(videoId));
    final film = detail.asData?.value.film;
    final resume = ref.watch(resumePositionProvider(videoId));
    final subscriptions =
        ref.watch(tagSubscriptionsProvider).value ?? const <String>{};

    return Scaffold(
      backgroundColor: context.colors.background,
      body: Stack(
        children: [
          const Positioned.fill(child: AmbientBackground()),
          detail.when(
            data: (value) => _DetailBody(
              detail: value,
              resume: resume,
              subscriptions: subscriptions,
              onToggleTag: (tag) =>
                  ref.read(tagSubscriptionsProvider.notifier).toggle(tag),
              onSearchTag: (tag) {
                ref.read(discoverSearchProvider.notifier).updateKeyword(tag);
                context.go('/discover');
              },
              onRefresh: () async {
                ref.invalidate(filmDetailProvider(videoId));
                try {
                  await ref.read(filmDetailProvider(videoId).future);
                } catch (_) {
                  // 错误由 provider 的 error 态呈现。
                }
              },
            ),
            loading: () => const DetailLoading(),
            error: (error, stack) {
              final copy = hanimeErrorCopy(error, fallback: '详情加载失败，请稍后重试');
              return DetailError(
                copy: copy,
                onRetry: () => ref.invalidate(filmDetailProvider(videoId)),
                onVerify: copy.action == HanimeErrorAction.verify
                    ? () async {
                        await ref
                            .read(cloudflareVerifierProvider)
                            .requestVerification();
                        ref.invalidate(filmDetailProvider(videoId));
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
                            context: {'screen': 'detail', 'action': 'user'},
                          ),
                        );
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('已上报，感谢反馈')),
                        );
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
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
                child: Row(
                  children: [
                    CircleIconButton(
                      icon: Icons.arrow_back_rounded,
                      onTap: () {
                        if (context.canPop()) {
                          context.pop();
                        } else {
                          context.go('/');
                        }
                      },
                      size: 38,
                      background: Colors.black.withValues(alpha: 0.35),
                      border: Colors.white.withValues(alpha: 0.16),
                      foreground: Colors.white.withValues(alpha: 0.88),
                    ),
                    const Spacer(),
                    if (film != null)
                      CircleIconButton(
                        icon: Icons.share_rounded,
                        semanticLabel: '分享影片',
                        onTap: () {
                          unawaited(
                            ref.read(shareServiceProvider).shareFilm(film),
                          );
                        },
                        size: 38,
                        background: Colors.black.withValues(alpha: 0.35),
                        border: Colors.white.withValues(alpha: 0.16),
                        foreground: Colors.white.withValues(alpha: 0.88),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailBody extends StatelessWidget {
  const _DetailBody({
    required this.detail,
    required this.resume,
    required this.subscriptions,
    required this.onToggleTag,
    required this.onSearchTag,
    required this.onRefresh,
  });

  final FilmDetail detail;
  final Duration? resume;
  final Set<String> subscriptions;
  final ValueChanged<String> onToggleTag;
  final ValueChanged<String> onSearchTag;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    final film = detail.film;
    final colors = context.colors;
    final playLocation = resume == null
        ? '/watch/${film.id}/play'
        : '/watch/${film.id}/play?t=${resume!.inSeconds}';

    return RefreshIndicator(
      onRefresh: onRefresh,
      color: colors.accent,
      backgroundColor: colors.surfaceHigh,
      child: ListView(
        padding: EdgeInsets.zero,
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        children: [
          DetailHero(film: film),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  film.title,
                  style: const TextStyle(
                    fontSize: 24,
                    height: 1.22,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (film.ratingPercent != null)
                      MetaChip(
                        icon: Icons.thumb_up_alt_rounded,
                        text:
                            '${film.ratingPercent}%'
                            '${detail.ratingCount == null ? '' : ' · ${detail.ratingCount}'}',
                      ),
                    if (film.viewsLabel != null)
                      MetaChip(
                        icon: Icons.visibility_rounded,
                        text: film.viewsLabel!,
                      ),
                    if (detail.releasedAtLabel != null)
                      MetaChip(
                        icon: Icons.calendar_today_rounded,
                        text: detail.releasedAtLabel!,
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Avatar(url: detail.uploaderAvatarUrl, size: 34),
                    const SizedBox(width: 9),
                    Text(
                      film.uploader ?? '未知作者',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: colors.textSecondary,
                      ),
                    ),
                    const Spacer(),
                    if (film.uploadedAtLabel != null)
                      Text(
                        film.uploadedAtLabel!,
                        style: TextStyle(
                          fontSize: 10.5,
                          color: colors.textTertiary,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: detail.sources.isEmpty
                            ? null
                            : () => context.push(playLocation),
                        icon: const Icon(Icons.play_arrow_rounded, size: 22),
                        label: Text(detail.sources.isEmpty ? '暂无播放地址' : '播放'),
                        style: FilledButton.styleFrom(
                          backgroundColor: colors.accent,
                          foregroundColor: colors.onAccent,
                          disabledBackgroundColor: colors.cardSurface,
                          disabledForegroundColor: colors.textTertiary,
                          padding: const EdgeInsets.symmetric(vertical: 15),
                          textStyle: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                          shape: const StadiumBorder(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    FavoriteButton(film: film),
                    const SizedBox(width: 10),
                    DownloadButton(film: film, sources: detail.sources),
                  ],
                ),
                if (detail.sources.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    '清晰度：${detail.sources.map((source) => source.label).join(' / ')}',
                    style: TextStyle(
                      fontSize: 10.5,
                      color: colors.textTertiary,
                    ),
                  ),
                ],
                if (film.tags.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final tag in film.tags)
                        _TagChip(
                          tag: tag,
                          subscribed: subscriptions.contains(tag),
                          onTap: () => onSearchTag(tag),
                          onToggleSubscription: () => onToggleTag(tag),
                        ),
                    ],
                  ),
                ],
                if (detail.description != null &&
                    detail.description!.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  DetailDescription(text: detail.description!),
                ],
              ],
            ),
          ),
          const SizedBox(height: 28),
          CommentSection(videoId: detail.film.id, count: detail.commentCount),
          if (detail.related.isNotEmpty) ...[
            const SizedBox(height: 28),
            SectionLane(
              section: HomeSection(
                title: '相关影片',
                kind: HomeSectionKind.poster,
                films: detail.related,
              ),
              onFilmTap: (film) => context.pushReplacement('/watch/${film.id}'),
            ),
          ],
          SizedBox(height: 32 + MediaQuery.paddingOf(context).bottom),
        ],
      ),
    );
  }
}

class _TagChip extends StatelessWidget {
  const _TagChip({
    required this.tag,
    required this.subscribed,
    required this.onTap,
    required this.onToggleSubscription,
  });

  final String tag;
  final bool subscribed;
  final VoidCallback onTap;
  final VoidCallback onToggleSubscription;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      decoration: BoxDecoration(
        color: subscribed
            ? colors.accent.withValues(alpha: 0.16)
            : colors.cardSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: subscribed ? colors.accentSoft : colors.cardBorder,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Pressable(
            onTap: onTap,
            semanticLabel: '搜索标签 $tag',
            semanticHint: '在发现页按该标签筛选',
            excludeChildSemantics: true,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(11, 6, 6, 6),
              child: Text(
                '# $tag',
                style: TextStyle(
                  fontSize: 10.5,
                  color: subscribed
                      ? colors.accentSoft
                      : colors.onGlassSecondary,
                ),
              ),
            ),
          ),
          Pressable(
            onTap: onToggleSubscription,
            semanticLabel: subscribed ? '取消订阅标签 $tag' : '订阅标签 $tag',
            semanticHint: subscribed ? '不再接收新片提醒' : '有新片时提醒',
            excludeChildSemantics: true,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(3, 6, 9, 6),
              child: Icon(
                subscribed
                    ? Icons.notifications_active_rounded
                    : Icons.notifications_none_rounded,
                size: 13,
                color: subscribed ? colors.accentSoft : colors.textTertiary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
