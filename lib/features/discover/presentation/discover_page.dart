import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/i18n/app_strings.dart';
import '../../../core/notifications/tag_alerts.dart';
import '../../../core/observability/error_reporter.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/cover_preloader.dart';
import '../../../domain/entities/film.dart';
import '../../../domain/entities/search.dart';
import '../../../shared/hanime_error_copy.dart';
import '../../../shared/widgets/glass_pill.dart';
import '../../../shared/widgets/hanime_error_action_button.dart';
import '../../../shared/widgets/poster_card.dart';
import '../../../shared/widgets/pressable.dart';
import '../../../shared/widgets/skeleton.dart';
import '../../cloudflare/cloudflare_verifier.dart';
import '../application/discover_search_notifier.dart';
import '../application/hot_ranking_provider.dart';
import '../application/search_history_notifier.dart';

class DiscoverPage extends ConsumerStatefulWidget {
  const DiscoverPage({super.key});

  @override
  ConsumerState<DiscoverPage> createState() => _DiscoverPageState();
}

class _DiscoverPageState extends ConsumerState<DiscoverPage> {
  final _searchController = TextEditingController();
  final _scrollController = ScrollController();
  Timer? _debounce;
  List<Film> _preloadedFilms = const [];

  /// 新一页结果到达后预加载该页前 6 张封面，网格滚到那里时命中宽度桶缓存。
  void _preloadNewFilms(List<Film> films) {
    if (films.isEmpty) return;
    final previous = _preloadedFilms;
    final samePrefix =
        previous.length <= films.length && _hasSamePrefix(previous, films);
    final start = samePrefix ? previous.length : 0;
    _preloadedFilms = films;
    if (start >= films.length) return;

    final pending = films.sublist(start);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final width = (MediaQuery.sizeOf(context).width - 16 * 2 - 14) / 2;
      ref
          .read(coverPreloaderProvider)
          .preloadFilms(context, pending, logicalWidth: width, limit: 6);
    });
  }

  bool _hasSamePrefix(List<Film> prefix, List<Film> next) {
    for (var i = 0; i < prefix.length; i++) {
      if (prefix[i].id != next[i].id) return false;
    }
    return true;
  }

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    final keyword = ref.read(discoverSearchProvider).query.keyword;
    if (keyword.isNotEmpty) {
      _searchController.value = TextEditingValue(
        text: keyword,
        selection: TextSelection.collapsed(offset: keyword.length),
      );
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 380), () {
      ref.read(discoverSearchProvider.notifier).updateKeyword(value);
    });
  }

  void _submit(String value) {
    _debounce?.cancel();
    final keyword = value.trim();
    if (keyword.isNotEmpty) {
      ref.read(searchHistoryProvider.notifier).record(keyword);
    }
    ref.read(discoverSearchProvider.notifier).updateKeyword(value);
  }

  void _applyHistory(String keyword) {
    _debounce?.cancel();
    _searchController.value = TextEditingValue(
      text: keyword,
      selection: TextSelection.collapsed(offset: keyword.length),
    );
    ref.read(searchHistoryProvider.notifier).record(keyword);
    ref.read(discoverSearchProvider.notifier).updateKeyword(keyword);
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    if (_scrollController.position.extentAfter > 480) return;
    ref.read(discoverSearchProvider.notifier).loadMore();
  }

  Future<void> _refresh(DiscoverSearchNotifier notifier) {
    ref.invalidate(hotRankingProvider);
    return notifier.refresh();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(discoverSearchProvider);
    final notifier = ref.read(discoverSearchProvider.notifier);
    final searchHistory = ref.watch(searchHistoryProvider);
    final queryEmpty = state.query.keyword.trim().isEmpty;
    final hotRanking = queryEmpty ? ref.watch(hotRankingProvider) : null;
    final resultIds = {for (final film in state.films) film.id};
    final hotFilms = [
      for (final film in hotRanking?.value ?? const <Film>[])
        if (!resultIds.contains(film.id)) film,
    ].take(5).toList(growable: false);
    final colors = context.colors;
    final strings = AppStrings.of(context);
    final genres = [strings.genreAll, ...hanimeGenres];
    final sorts = [
      _SortOption(strings.sortOverall, null),
      _SortOption(strings.sortLatest, SearchSort.latest),
      _SortOption(strings.sortWeek, SearchSort.week),
      _SortOption(strings.sortMostViewed, SearchSort.views),
      _SortOption(strings.sortTopRated, SearchSort.liked),
    ];

    // 搜索结果同样参与标签订阅提醒；翻页只补查新增条目（已见集合自动去重）。
    ref.listen<List<Film>>(
      discoverSearchProvider.select((value) => value.films),
      (_, films) {
        if (films.isEmpty) return;
        unawaited(ref.read(tagAlertServiceProvider).scan(films));
      },
    );
    if (state.films.isNotEmpty) {
      unawaited(ref.read(tagAlertServiceProvider).scan(state.films));
      _preloadNewFilms(state.films);
    }

    // 首页标签跳进来时，把外部设置的关键词同步到输入框。
    ref.listen<String>(
      discoverSearchProvider.select((value) => value.query.keyword),
      (previous, next) {
        if (_searchController.text == next) return;
        _searchController.value = TextEditingValue(
          text: next,
          selection: TextSelection.collapsed(offset: next.length),
        );
      },
    );

    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        onRefresh: () => _refresh(notifier),
        color: colors.accent,
        backgroundColor: colors.surfaceHigh,
        child: CustomScrollView(
          controller: _scrollController,
          scrollCacheExtent: const ScrollCacheExtent.pixels(500),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                child: Row(
                  children: [
                    Text(
                      strings.discoverTitle,
                      style: const TextStyle(
                        fontSize: 34,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.8,
                      ),
                    ),
                    const Spacer(),
                    GlassPill(
                      label: strings.refresh,
                      icon: Icons.refresh_rounded,
                      onTap: state.loading ? null : () => _refresh(notifier),
                    ),
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
                child: _SearchField(
                  controller: _searchController,
                  onChanged: _onChanged,
                  onSubmitted: _submit,
                  onClear: () {
                    _searchController.clear();
                    _submit('');
                  },
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 0, 0),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  child: Row(
                    children: [
                      for (final genre in genres)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: GlassPill(
                            label: genre,
                            selected: genre == strings.genreAll
                                ? state.query.genre == null
                                : state.query.genre == genre,
                            onTap: () => notifier.setGenre(
                              genre == strings.genreAll ? null : genre,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 0, 0),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  child: Row(
                    children: [
                      for (final option in sorts)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: GlassPill(
                            label: option.label,
                            selected: state.query.sort == option.sort,
                            onTap: () => notifier.setSort(option.sort),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            if (queryEmpty && searchHistory.isNotEmpty)
              SliverToBoxAdapter(
                child: _RecentSearches(
                  items: searchHistory,
                  onSelected: _applyHistory,
                  onRemove: (keyword) =>
                      ref.read(searchHistoryProvider.notifier).remove(keyword),
                  onClear: () =>
                      ref.read(searchHistoryProvider.notifier).clear(),
                ),
              ),
            if (queryEmpty && hotFilms.isNotEmpty)
              SliverToBoxAdapter(
                child: _HotRanking(
                  films: hotFilms,
                  onSelected: (film) => context.push('/watch/${film.id}'),
                ),
              ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 24, 16, 14),
                child: Row(
                  children: [
                    Text(
                      state.query.keyword.trim().isEmpty
                          ? strings.libraryHeading
                          : '“${state.query.keyword.trim()}”',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Spacer(),
                    if (!state.loading)
                      Text(
                        strings.filmsCount(state.films.length),
                        style: TextStyle(
                          fontSize: 11,
                          color: colors.textTertiary,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (state.loading)
              const _LoadingGrid()
            else if (state.error != null && state.films.isEmpty)
              SliverToBoxAdapter(
                child: Builder(
                  builder: (context) {
                    final copy = hanimeErrorCopy(state.error!);
                    return _ErrorState(
                      copy: copy,
                      onRetry: notifier.retry,
                      onVerify: copy.action == HanimeErrorAction.verify
                          ? () async {
                              await ref
                                  .read(cloudflareVerifierProvider)
                                  .requestVerification();
                              notifier.retry();
                            }
                          : null,
                      onViewCached: copy.action == HanimeErrorAction.cached
                          ? () => context.go('/library')
                          : null,
                      onReport: copy.action == HanimeErrorAction.report
                          ? () {
                              unawaited(
                                AppErrorReporter.instance.report(
                                  state.error!,
                                  StackTrace.current,
                                  category: ErrorCategory.parse,
                                  context: {
                                    'screen': 'discover',
                                    'action': 'user',
                                  },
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
              )
            else if (state.films.isEmpty)
              SliverToBoxAdapter(
                child: _EmptyState(
                  hasQuery: !state.query.isEmpty,
                  onBrowse: notifier.refresh,
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverGrid(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 20,
                    crossAxisSpacing: 14,
                    childAspectRatio: 0.60,
                  ),
                  delegate: SliverChildBuilderDelegate((context, index) {
                    final film = state.films[index];
                    return PosterCard(
                      film: film,
                      onTap: () => context.push('/watch/${film.id}'),
                    );
                  }, childCount: state.films.length),
                ),
              ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
                child: _ListFooter(state: state, notifier: notifier),
              ),
            ),
            SliverToBoxAdapter(
              child: SizedBox(
                height: 120 + MediaQuery.paddingOf(context).bottom,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.controller,
    required this.onChanged,
    required this.onSubmitted,
    required this.onClear,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSubmitted;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Container(
      constraints: const BoxConstraints(minHeight: 52),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: colors.cardSurface,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: colors.cardBorder),
      ),
      child: Row(
        children: [
          Icon(Icons.search_rounded, size: 20, color: colors.onGlassSecondary),
          const SizedBox(width: 11),
          Expanded(
            child: TextField(
              controller: controller,
              onChanged: onChanged,
              onSubmitted: onSubmitted,
              textInputAction: TextInputAction.search,
              style: const TextStyle(fontSize: 13.5),
              cursorColor: colors.accent,
              decoration: InputDecoration(
                isCollapsed: true,
                border: InputBorder.none,
                hintText: AppStrings.of(context).searchHint,
                hintStyle: TextStyle(
                  fontSize: 13.5,
                  color: colors.textTertiary,
                ),
              ),
            ),
          ),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: controller,
            builder: (context, value, _) {
              if (value.text.isEmpty) {
                return Icon(
                  Icons.tune_rounded,
                  size: 18,
                  color: colors.onGlassSecondary,
                );
              }
              return _ClearButton(onTap: onClear);
            },
          ),
        ],
      ),
    );
  }
}

class _ClearButton extends StatelessWidget {
  const _ClearButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Icon(
          Icons.close_rounded,
          size: 17,
          color: context.colors.onGlassSecondary,
        ),
      ),
    );
  }
}

class _ListFooter extends StatelessWidget {
  const _ListFooter({required this.state, required this.notifier});

  final DiscoverSearchState state;
  final DiscoverSearchNotifier notifier;

  @override
  Widget build(BuildContext context) {
    if (state.films.isEmpty) return const SizedBox.shrink();
    final strings = AppStrings.of(context);

    if (state.loadingMore) {
      return Center(
        child: SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: context.colors.accentSoft,
          ),
        ),
      );
    }

    if (state.error != null) {
      return Center(
        child: Column(
          children: [
            Text(
              hanimeErrorCopy(state.error!).message,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11.5,
                color: context.colors.textTertiary,
              ),
            ),
            TextButton(
              onPressed: notifier.loadMore,
              child: Text(strings.retry),
            ),
          ],
        ),
      );
    }

    if (state.hasMore) {
      return Center(
        child: TextButton(
          onPressed: notifier.loadMore,
          child: Text(strings.loadMore),
        ),
      );
    }

    return Center(
      child: Text(
        strings.endOfList,
        style: TextStyle(fontSize: 11, color: context.colors.textTertiary),
      ),
    );
  }
}

class _LoadingGrid extends StatelessWidget {
  const _LoadingGrid();

  @override
  Widget build(BuildContext context) {
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      sliver: SliverGrid(
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: 20,
          crossAxisSpacing: 14,
          childAspectRatio: 0.60,
        ),
        delegate: SliverChildBuilderDelegate(
          (context, index) => const SkeletonPoster(),
          childCount: 6,
        ),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({
    required this.copy,
    required this.onRetry,
    this.onVerify,
    this.onViewCached,
    this.onReport,
  });

  final HanimeErrorCopy copy;
  final VoidCallback onRetry;
  final VoidCallback? onVerify;
  final VoidCallback? onViewCached;
  final VoidCallback? onReport;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 40, 16, 20),
      child: Container(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: colors.cardSurface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: colors.cardBorder),
        ),
        child: Column(
          children: [
            Icon(Icons.cloud_off_rounded, size: 30, color: colors.textTertiary),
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
              const SizedBox(height: 5),
              Text(
                copy.hint!,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11, color: colors.textTertiary),
              ),
            ],
            const SizedBox(height: 8),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextButton(
                  onPressed: onRetry,
                  child: Text(AppStrings.of(context).retry),
                ),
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

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.hasQuery, required this.onBrowse});

  final bool hasQuery;
  final VoidCallback onBrowse;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final strings = AppStrings.of(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 46, 16, 20),
      child: Column(
        children: [
          Icon(
            hasQuery ? Icons.search_off_rounded : Icons.explore_rounded,
            size: 34,
            color: colors.textTertiary,
          ),
          const SizedBox(height: 14),
          Text(
            hasQuery ? strings.noResultsTitle : strings.startTitle,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          Text(
            hasQuery ? strings.noResultsHint : strings.startHint,
            style: TextStyle(fontSize: 11.5, color: colors.textTertiary),
          ),
          if (!hasQuery) ...[
            const SizedBox(height: 16),
            FilledButton(
              onPressed: onBrowse,
              style: FilledButton.styleFrom(
                backgroundColor: colors.accent,
                foregroundColor: colors.onAccent,
                textStyle: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
                shape: const StadiumBorder(),
              ),
              child: Text(strings.browseLatest),
            ),
          ],
        ],
      ),
    );
  }
}

class _RecentSearches extends StatelessWidget {
  const _RecentSearches({
    required this.items,
    required this.onSelected,
    required this.onRemove,
    required this.onClear,
  });

  final List<String> items;
  final ValueChanged<String> onSelected;
  final ValueChanged<String> onRemove;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final strings = AppStrings.of(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.history_rounded, size: 16, color: colors.textTertiary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  strings.recentSearches,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.3,
                    color: colors.textSecondary,
                  ),
                ),
              ),
              TextButton(
                key: const Key('clear-search-history'),
                onPressed: onClear,
                style: TextButton.styleFrom(
                  foregroundColor: colors.textTertiary,
                  textStyle: const TextStyle(fontSize: 11),
                  minimumSize: const Size(0, 30),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                child: Text(strings.clear),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final keyword in items)
                _HistoryChip(
                  key: ValueKey('history-chip-$keyword'),
                  label: keyword,
                  removeLabel: '${strings.removeSearchHistory} $keyword',
                  onTap: () => onSelected(keyword),
                  onRemove: () => onRemove(keyword),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HistoryChip extends StatelessWidget {
  const _HistoryChip({
    super.key,
    required this.label,
    required this.removeLabel,
    required this.onTap,
    required this.onRemove,
  });

  final String label;
  final String removeLabel;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Container(
      decoration: BoxDecoration(
        color: colors.cardSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colors.cardBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Pressable(
            key: ValueKey('history-select-$label'),
            onTap: onTap,
            scale: 0.96,
            semanticLabel: label,
            excludeChildSemantics: true,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 210),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: colors.textPrimary,
                  ),
                ),
              ),
            ),
          ),
          Semantics(
            button: true,
            label: removeLabel,
            child: Pressable(
              key: ValueKey('history-remove-$label'),
              onTap: onRemove,
              scale: 0.9,
              excludeChildSemantics: true,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(4, 7, 10, 7),
                child: Icon(
                  Icons.close_rounded,
                  size: 15,
                  color: colors.textTertiary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HotRanking extends StatelessWidget {
  const _HotRanking({required this.films, required this.onSelected});

  final List<Film> films;
  final ValueChanged<Film> onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final strings = AppStrings.of(context);
    final scale = MediaQuery.textScalerOf(context)
        .scale(1.0)
        .clamp(1.0, 3.0)
        .toDouble();
    final itemHeight = 196 + 36 * scale;

    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: Row(
              children: [
                Icon(
                  Icons.local_fire_department_rounded,
                  size: 18,
                  color: colors.accentSoft,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    strings.hotRankingTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    strings.hotRankingHint,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.end,
                    style: TextStyle(
                      fontSize: 10.5,
                      color: colors.textTertiary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            height: itemHeight,
            child: ListView.separated(
              key: const Key('hot-ranking-list'),
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              physics: const BouncingScrollPhysics(),
              itemCount: films.length,
              separatorBuilder: (context, index) => const SizedBox(width: 12),
              itemBuilder: (context, index) {
                final film = films[index];
                return SizedBox(
                  key: ValueKey('hot-rank-${index + 1}'),
                  width: 132,
                  child: Stack(
                    children: [
                      PosterCard(
                        film: film,
                        width: 132,
                        showFavorite: false,
                        onTap: () => onSelected(film),
                      ),
                      Positioned(
                        top: 6,
                        left: 6,
                        child: Container(
                          width: 24,
                          height: 24,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: colors.accent,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Text(
                            '${index + 1}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: colors.onAccent,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _SortOption {
  const _SortOption(this.label, this.sort);

  final String label;
  final SearchSort? sort;
}
