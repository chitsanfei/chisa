import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/i18n/app_strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/providers/download_providers.dart';
import '../../../data/providers/favorite_providers.dart';
import '../../../data/providers/history_providers.dart';
import '../../../domain/entities/download_entry.dart';
import '../../../domain/entities/favorite_film.dart';
import '../../../domain/entities/watch_history_entry.dart';
import '../../../shared/widgets/glass_pill.dart';
import '../../downloads/presentation/download_tile.dart';
import 'widgets/library_states.dart';
import 'widgets/library_tiles.dart';

/// 收藏与观看历史：只读本地快照，不请求网络。
class LibraryPage extends ConsumerStatefulWidget {
  const LibraryPage({super.key});

  @override
  ConsumerState<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends ConsumerState<LibraryPage> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final favorites = ref.watch(favoritesProvider);
    final history = ref.watch(historyProvider);
    final downloads = ref.watch(downloadsProvider);
    final favoriteCount = favorites.value?.length ?? 0;
    final historyCount = history.value?.length ?? 0;
    final downloadCount = downloads.value?.length ?? 0;
    final showHistory = _tab == 1;
    final showDownloads = _tab == 2;
    final colors = context.colors;
    final strings = AppStrings.of(context);

    return SafeArea(
      bottom: false,
      child: CustomScrollView(
        scrollCacheExtent: const ScrollCacheExtent.pixels(500),
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    strings.libraryTitle,
                    style: const TextStyle(
                      fontSize: 34,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.8,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    strings.librarySubtitle,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: colors.textTertiary,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            GlassPill(
                              label: strings.favoritesTab(favoriteCount),
                              selected: !showHistory,
                              onTap: () => setState(() => _tab = 0),
                            ),
                            GlassPill(
                              label: strings.historyTab(historyCount),
                              selected: showHistory,
                              onTap: () => setState(() => _tab = 1),
                            ),
                            GlassPill(
                              label: strings.downloadsTab(downloadCount),
                              selected: showDownloads,
                              onTap: () => setState(() => _tab = 2),
                            ),
                          ],
                        ),
                      ),
                      if (showHistory && historyCount > 0)
                        TextButton(
                          onPressed: () => _confirmClearHistory(context),
                          style: TextButton.styleFrom(
                            foregroundColor: colors.textTertiary,
                            textStyle: const TextStyle(fontSize: 11.5),
                          ),
                          child: Text(strings.clear),
                        )
                      else if (showDownloads)
                        TextButton.icon(
                          key: const Key('open-download-manager'),
                          onPressed: () => context.push('/downloads'),
                          icon: const Icon(Icons.tune_rounded, size: 15),
                          label: Text(strings.manageDownloads),
                          style: TextButton.styleFrom(
                            foregroundColor: colors.accentSoft,
                            textStyle: const TextStyle(fontSize: 11.5),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 18),
                ],
              ),
            ),
          ),
          if (showHistory)
            _buildHistory(context, history)
          else if (showDownloads)
            _buildDownloads(context, downloads)
          else
            _buildFavorites(context, favorites),
          SliverToBoxAdapter(
            child: SizedBox(height: 120 + MediaQuery.paddingOf(context).bottom),
          ),
        ],
      ),
    );
  }

  Widget _buildFavorites(
    BuildContext context,
    AsyncValue<List<FavoriteFilm>> favorites,
  ) {
    return favorites.when(
      loading: () => const LibraryLoadingSliver(),
      error: (error, stack) =>
          const LibraryEmptySliver(child: EmptyFavorites()),
      data: (items) => items.isEmpty
          ? const LibraryEmptySliver(child: EmptyFavorites())
          : SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              sliver: SliverList.builder(
                itemCount: items.length,
                itemBuilder: (context, index) =>
                    FavoriteTile(favorite: items[index]),
              ),
            ),
    );
  }

  Widget _buildHistory(
    BuildContext context,
    AsyncValue<List<WatchHistoryEntry>> history,
  ) {
    return history.when(
      loading: () => const LibraryLoadingSliver(),
      error: (error, stack) => const LibraryEmptySliver(child: EmptyHistory()),
      data: (entries) => entries.isEmpty
          ? const LibraryEmptySliver(child: EmptyHistory())
          : SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              sliver: SliverList.builder(
                itemCount: entries.length,
                itemBuilder: (context, index) =>
                    HistoryTile(entry: entries[index]),
              ),
            ),
    );
  }

  Widget _buildDownloads(
    BuildContext context,
    AsyncValue<List<DownloadEntry>> downloads,
  ) {
    return downloads.when(
      loading: () => const LibraryLoadingSliver(),
      error: (error, stack) =>
          const LibraryEmptySliver(child: _EmptyDownloads()),
      data: (entries) => entries.isEmpty
          ? const LibraryEmptySliver(child: _EmptyDownloads())
          : SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              sliver: SliverList.builder(
                itemCount: entries.length,
                itemBuilder: (context, index) =>
                    DownloadTile(entry: entries[index]),
              ),
            ),
    );
  }

  Future<void> _confirmClearHistory(BuildContext context) async {
    final strings = AppStrings.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: context.colors.surfaceHigh,
        title: Text(strings.clearHistoryTitle),
        content: Text(strings.clearHistoryBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(strings.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(strings.clear),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await ref.read(historyProvider.notifier).clear();
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(strings.clearFailed)));
    }
  }
}

class _EmptyDownloads extends StatelessWidget {
  const _EmptyDownloads();

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final strings = AppStrings.of(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 70, 24, 20),
      child: Column(
        children: [
          Icon(
            Icons.download_for_offline_outlined,
            size: 34,
            color: colors.textTertiary,
          ),
          const SizedBox(height: 14),
          Text(
            strings.emptyDownloadsTitle,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          Text(
            strings.emptyDownloadsBody,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 11.5, color: colors.textTertiary),
          ),
        ],
      ),
    );
  }
}
