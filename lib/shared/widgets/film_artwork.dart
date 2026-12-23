import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/utils/image_urls.dart';
import '../../domain/entities/film.dart';

/// 没有封面图时的确定性海报。
///
/// 用种子从固定调色板里取一套渐变，叠抽象光斑、斜线与细环，
/// 再加一个大号标题首字，保证列表看起来像「有人设计过」。
class FilmArtwork extends StatelessWidget {
  const FilmArtwork({
    super.key,
    required this.film,
    this.borderRadius = const BorderRadius.all(Radius.circular(18)),
    this.showGlyph = true,
  });

  final Film film;
  final BorderRadius borderRadius;
  final bool showGlyph;

  static const List<List<Color>> _palettes = [
    [Color(0xFF2A1233), Color(0xFF6E2438), Color(0xFF120A18)],
    [Color(0xFF0E2233), Color(0xFF1E4E5E), Color(0xFF071016)],
    [Color(0xFF33200E), Color(0xFF7A3E24), Color(0xFF150B06)],
    [Color(0xFF1B1533), Color(0xFF3D3A78), Color(0xFF0A0916)],
    [Color(0xFF2E1320), Color(0xFF7C4B2E), Color(0xFF12090D)],
    [Color(0xFF12261F), Color(0xFF2F6B4A), Color(0xFF08110D)],
    [Color(0xFF241426), Color(0xFF5C3A6E), Color(0xFF0E0810)],
    [Color(0xFF2B1A12), Color(0xFF6B4B2A), Color(0xFF120A07)],
  ];

  @override
  Widget build(BuildContext context) {
    final palette = _palettes[film.artworkSeed % _palettes.length];
    final glyph = film.title.isEmpty ? '·' : film.title.substring(0, 1);

    return ClipRRect(
      borderRadius: borderRadius,
      child: Stack(
        fit: StackFit.expand,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: palette,
                stops: const [0, 0.55, 1],
              ),
            ),
          ),
          CustomPaint(
            painter: _ArtworkPainter(
              seed: film.artworkSeed,
              glow: palette[1],
              accent: palette[0],
            ),
          ),
          if (showGlyph)
            Positioned(
              right: 4,
              bottom: -22,
              child: Text(
                glyph,
                style: TextStyle(
                  fontSize: 108,
                  fontWeight: FontWeight.w900,
                  height: 1,
                  color: Colors.white.withValues(alpha: 0.12),
                ),
              ),
            ),
          // 真实封面盖在程序化海报上：加载中/失败时仍有一张好看的底图。
          if (film.coverUrl != null)
            Positioned.fill(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final dpr = MediaQuery.devicePixelRatioOf(context);
                  final cacheWidth = constraints.maxWidth.isFinite
                      ? imageCacheWidth(constraints.maxWidth, dpr)
                      : null;
                  return CachedNetworkImage(
                    imageUrl: film.coverUrl!,
                    cacheKey: stableImageCacheKey(film.coverUrl!),
                    memCacheWidth: cacheWidth,
                    maxWidthDiskCache: cacheWidth,
                    maxHeightDiskCache: imageCacheHeightForWidth(cacheWidth),
                    fit: BoxFit.cover,
                    fadeInDuration: const Duration(milliseconds: 220),
                    placeholder: (context, url) => const SizedBox.shrink(),
                    errorWidget: (context, url, error) =>
                        const SizedBox.shrink(),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _ArtworkPainter extends CustomPainter {
  const _ArtworkPainter({
    required this.seed,
    required this.glow,
    required this.accent,
  });

  final int seed;
  final Color glow;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final random = math.Random(seed * 7919 + 13);

    for (var i = 0; i < 3; i++) {
      final center = Offset(
        size.width * (0.15 + 0.7 * random.nextDouble()),
        size.height * (0.10 + 0.55 * random.nextDouble()),
      );
      final radius = size.shortestSide * (0.28 + 0.30 * random.nextDouble());
      final color = i.isEven ? glow : accent;
      final paint = Paint()
        ..shader = RadialGradient(
          colors: [color.withValues(alpha: 0.55), color.withValues(alpha: 0)],
        ).createShader(Rect.fromCircle(center: center, radius: radius));
      canvas.drawCircle(center, radius, paint);
    }

    final line = Paint()
      ..color = Colors.white.withValues(alpha: 0.045)
      ..strokeWidth = 1;
    for (var i = -3; i <= 6; i++) {
      final x = size.width * i / 6;
      canvas.drawLine(
        Offset(x, -size.height * 0.2),
        Offset(x + size.height * 0.55, size.height * 1.2),
        line,
      );
    }

    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = Colors.white.withValues(alpha: 0.12);
    canvas.drawCircle(
      Offset(size.width * 0.78, size.height * 0.28),
      size.shortestSide * 0.18,
      ring,
    );
  }

  @override
  bool shouldRepaint(_ArtworkPainter oldDelegate) {
    return oldDelegate.seed != seed ||
        oldDelegate.glow != glow ||
        oldDelegate.accent != accent;
  }
}
