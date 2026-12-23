import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../domain/entities/film.dart';
import 'favorite_button.dart';
import 'film_artwork.dart';
import 'meta_badge.dart';
import 'pressable.dart';

/// 3:4 海报卡。width 为空时由父级约束决定（例如网格）。
class PosterCard extends StatelessWidget {
  const PosterCard({
    super.key,
    required this.film,
    this.width,
    this.onTap,
    this.showFavorite = true,
  });

  final Film film;
  final double? width;
  final VoidCallback? onTap;
  final bool showFavorite;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        AspectRatio(
          aspectRatio: 3 / 4,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Stack(
              fit: StackFit.expand,
              children: [
                FilmArtwork(film: film, borderRadius: BorderRadius.zero),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.transparent, Color(0x99000000)],
                      stops: [0.55, 1.0],
                    ),
                  ),
                ),
                Positioned(
                  right: 8,
                  bottom: 8,
                  child: film.displayDuration.isEmpty
                      ? const SizedBox.shrink()
                      : MetaBadge(text: film.displayDuration),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 9),
        Text(
          film.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            height: 1.2,
            color: colors.textPrimary,
          ),
        ),
        const SizedBox(height: 3),
        if (film.tags.isNotEmpty)
          Text(
            film.tags.take(2).join(' · '),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 10.5, color: colors.textTertiary),
          ),
      ],
    );

    final card = Pressable(
      onTap: onTap,
      semanticLabel: film.title,
      semanticHint: '查看详情',
      excludeChildSemantics: true,
      child: width == null ? body : SizedBox(width: width, child: body),
    );
    if (!showFavorite) return card;

    // 收藏角标放在卡片语义之外，否则它的「收藏」按钮会被整卡语义吞掉。
    return Stack(
      children: [
        card,
        Positioned(top: 8, right: 8, child: FavoriteBadge(film: film)),
      ],
    );
  }
}
