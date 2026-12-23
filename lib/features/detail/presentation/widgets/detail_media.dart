import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/image_urls.dart';
import '../../../../domain/entities/film.dart';
import '../../../../shared/widgets/film_artwork.dart';

class DetailHero extends StatelessWidget {
  const DetailHero({super.key, required this.film});

  final Film film;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return SizedBox(
      height: 340,
      child: Stack(
        fit: StackFit.expand,
        children: [
          FilmArtwork(
            film: film,
            borderRadius: BorderRadius.zero,
            showGlyph: false,
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  const Color(0x66000000),
                  Colors.transparent,
                  const Color(0xCC07060B),
                  colors.background,
                ],
                stops: const [0.0, 0.35, 0.78, 1.0],
              ),
            ),
          ),
          if (film.durationLabel != null)
            Positioned(
              right: 18,
              bottom: 24,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.14),
                  ),
                ),
                child: Text(
                  film.durationLabel!,
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class DetailDescription extends StatefulWidget {
  const DetailDescription({super.key, required this.text});

  final String text;

  @override
  State<DetailDescription> createState() => _DetailDescriptionState();
}

class _DetailDescriptionState extends State<DetailDescription> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.text,
          maxLines: _expanded ? null : 5,
          overflow: _expanded ? null : TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 12,
            height: 1.6,
            color: context.colors.textSecondary,
          ),
        ),
        const SizedBox(height: 4),
        GestureDetector(
          onTap: () => setState(() => _expanded = !_expanded),
          child: Text(
            _expanded ? '收起' : '展开简介',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: context.colors.accentSoft,
            ),
          ),
        ),
      ],
    );
  }
}

class Avatar extends StatelessWidget {
  const Avatar({super.key, required this.url, required this.size});

  final String? url;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final fallback = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: colors.cardSurface,
        border: Border.all(color: colors.cardBorder),
      ),
      child: Icon(
        Icons.person_rounded,
        size: size * 0.55,
        color: colors.textTertiary,
      ),
    );

    if (url == null || url!.isEmpty) return fallback;
    final cacheWidth = imageCacheWidth(
      size,
      MediaQuery.devicePixelRatioOf(context),
    );

    return ClipOval(
      child: CachedNetworkImage(
        imageUrl: url!,
        cacheKey: stableImageCacheKey(url!),
        width: size,
        height: size,
        memCacheWidth: cacheWidth,
        maxWidthDiskCache: cacheWidth,
        fit: BoxFit.cover,
        placeholder: (context, url) => fallback,
        errorWidget: (context, url, error) => fallback,
      ),
    );
  }
}

class MetaChip extends StatelessWidget {
  const MetaChip({super.key, required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: colors.cardSurface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colors.cardBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11.5, color: colors.accentSoft),
          const SizedBox(width: 5),
          Text(
            text,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w500,
              color: colors.onGlassSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
