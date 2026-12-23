import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../data/providers/favorite_providers.dart';
import '../../../../data/providers/history_providers.dart';
import '../../../../domain/entities/favorite_film.dart';
import '../../../../domain/entities/watch_history_entry.dart';
import '../../../../shared/widgets/circle_icon_button.dart';
import '../../../../shared/widgets/film_artwork.dart';
import '../../../../shared/widgets/pressable.dart';

class FavoriteTile extends ConsumerWidget {
  const FavoriteTile({super.key, required this.favorite});

  final FavoriteFilm favorite;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final film = favorite.film;
    final colors = context.colors;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Pressable(
        onTap: () => context.push('/watch/${film.id}'),
        scale: 0.985,
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: colors.cardSurface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: colors.cardBorder),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 84,
                child: AspectRatio(
                  aspectRatio: 3 / 4,
                  child: FilmArtwork(
                    film: film,
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        film.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13.5,
                          height: 1.35,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (film.tags.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          film.tags.take(3).join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10.5,
                            color: colors.textTertiary,
                          ),
                        ),
                      ],
                      const SizedBox(height: 7),
                      Text(
                        [
                          film.displayDuration,
                          if (film.uploader != null) film.uploader!,
                        ].where((part) => part.isNotEmpty).join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10.5,
                          color: colors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        _savedLabel(favorite.savedAt),
                        style: TextStyle(
                          fontSize: 9.5,
                          color: colors.textTertiary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 6),
              CircleIconButton(
                icon: Icons.bookmark_remove_outlined,
                semanticLabel: '取消收藏',
                size: 32,
                iconSize: 16,
                background: colors.cardSurface,
                border: colors.cardBorder,
                foreground: colors.onGlassSecondary,
                onTap: () => _remove(context, ref),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _remove(BuildContext context, WidgetRef ref) async {
    try {
      await ref.read(favoritesProvider.notifier).remove(favorite.film.id);
      if (!context.mounted) return;
      _toast(context, '已取消收藏');
    } catch (_) {
      if (!context.mounted) return;
      _toast(context, '取消收藏失败，请稍后重试');
    }
  }
}

class HistoryTile extends ConsumerWidget {
  const HistoryTile({super.key, required this.entry});

  final WatchHistoryEntry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final film = entry.film;
    final resume = entry.isFinished ? null : entry.position;
    final colors = context.colors;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Pressable(
        onTap: () => _open(context, resume),
        scale: 0.985,
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: colors.cardSurface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: colors.cardBorder),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 84,
                child: AspectRatio(
                  aspectRatio: 3 / 4,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      FilmArtwork(
                        film: film,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        child: ClipRRect(
                          borderRadius: const BorderRadius.only(
                            bottomLeft: Radius.circular(12),
                            bottomRight: Radius.circular(12),
                          ),
                          child: LinearProgressIndicator(
                            value: entry.progress,
                            minHeight: 3,
                            backgroundColor: Colors.black.withValues(
                              alpha: 0.45,
                            ),
                            valueColor: AlwaysStoppedAnimation(colors.accent),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        film.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13.5,
                          height: 1.35,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        entry.isFinished
                            ? '已看完'
                            : '继续观看 · 剩 ${_format(entry.remaining)}',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: colors.accentSoft,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        [
                          if (film.uploader != null) film.uploader!,
                          _updatedLabel(entry.updatedAt),
                        ].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10,
                          color: colors.textTertiary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 6),
              CircleIconButton(
                icon: Icons.close_rounded,
                semanticLabel: '删除记录',
                size: 32,
                iconSize: 16,
                background: colors.cardSurface,
                border: colors.cardBorder,
                foreground: colors.onGlassSecondary,
                onTap: () => _remove(context, ref),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _open(BuildContext context, Duration? resume) {
    final query = resume == null ? '' : '?t=${resume.inSeconds}';
    context.push('/watch/${entry.film.id}/play$query');
  }

  Future<void> _remove(BuildContext context, WidgetRef ref) async {
    try {
      await ref.read(historyProvider.notifier).remove(entry.film.id);
      if (!context.mounted) return;
      _toast(context, '已删除观看记录');
    } catch (_) {
      if (!context.mounted) return;
      _toast(context, '删除失败，请稍后重试');
    }
  }
}

void _toast(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        duration: const Duration(milliseconds: 1400),
        content: Text(message),
      ),
    );
}

String _savedLabel(DateTime savedAt) {
  final now = DateTime.now();
  final date = '${savedAt.month}月${savedAt.day}日';
  if (savedAt.year == now.year &&
      savedAt.month == now.month &&
      savedAt.day == now.day) {
    return '今天收藏';
  }
  if (savedAt.year != now.year) return '${savedAt.year}年$date 收藏';
  return '$date 收藏';
}

String _updatedLabel(DateTime updatedAt) {
  final now = DateTime.now();
  if (updatedAt.year == now.year &&
      updatedAt.month == now.month &&
      updatedAt.day == now.day) {
    return '今天';
  }
  final date = '${updatedAt.month}月${updatedAt.day}日';
  if (updatedAt.year != now.year) return '${updatedAt.year}年$date';
  return date;
}

String _format(Duration duration) {
  final total = duration.inSeconds;
  final hours = total ~/ 3600;
  final minutes = (total % 3600) ~/ 60;
  final seconds = total % 60;
  final body =
      '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  return hours > 0 ? '$hours:$body' : body;
}
