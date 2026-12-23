import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../domain/entities/film.dart';
import 'film_artwork.dart';
import 'meta_badge.dart';
import 'pressable.dart';

/// 继续观看的宽卡：封面 + 集数 + 进度条。
class ContinueCard extends StatelessWidget {
  const ContinueCard({super.key, required this.film, this.onTap});

  final Film film;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final double progress = (film.progress ?? 0).clamp(0.0, 1.0).toDouble();

    return SizedBox(
      width: 238,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 148),
        child: Pressable(
          onTap: onTap,
          semanticLabel: '继续观看 ${film.title}',
          semanticHint: '从上次位置继续播放',
          excludeChildSemantics: true,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: Stack(
              children: [
                Positioned.fill(
                  child: FilmArtwork(
                    film: film,
                    borderRadius: BorderRadius.zero,
                    showGlyph: false,
                  ),
                ),
                const Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0x14000000), Color(0xD907060B)],
                        stops: [0.25, 1.0],
                      ),
                    ),
                  ),
                ),
                Center(
                  child: Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.black.withValues(alpha: 0.34),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.22),
                      ),
                    ),
                    child: const Icon(
                      Icons.play_arrow_rounded,
                      size: 24,
                      color: Colors.white,
                    ),
                  ),
                ),
                Align(
                  alignment: Alignment.bottomLeft,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(13, 40, 13, 11),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            if (film.progressLabel != null)
                              MetaBadge(text: film.progressLabel!),
                            const Spacer(),
                            Text(
                              '${(progress * 100).round()}%',
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w600,
                                color: Colors.white.withValues(alpha: 0.62),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 7),
                        Text(
                          film.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            height: 1.1,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(2),
                          child: LinearProgressIndicator(
                            value: progress,
                            minHeight: 3,
                            backgroundColor: Colors.white.withValues(
                              alpha: 0.18,
                            ),
                            valueColor: AlwaysStoppedAnimation(
                              context.colors.accent,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
