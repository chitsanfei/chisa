import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../domain/entities/film.dart';
import '../../domain/entities/home_feed.dart';
import 'continue_card.dart';
import 'poster_card.dart';

/// 首页的一条横向泳道（继续观看 / 热门 / 新作……）。
class SectionLane extends StatelessWidget {
  const SectionLane({
    super.key,
    required this.section,
    this.onFilmTap,
    this.onContinueTap,
  });

  final HomeSection section;
  final ValueChanged<Film>? onFilmTap;

  /// 继续观看卡片单独处理：点击时带上历史进度 `?t=`。
  final ValueChanged<Film>? onContinueTap;

  bool get _wide => section.kind == HomeSectionKind.continueWatching;

  Widget _card(Film film) {
    final handler = _wide ? onContinueTap ?? onFilmTap : onFilmTap;
    final tap = handler == null ? null : () => handler(film);
    return _wide
        ? ContinueCard(film: film, onTap: tap)
        : PosterCard(film: film, width: 132, onTap: tap);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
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
                section.title,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.2,
                ),
              ),
              const Spacer(),
              Text(
                '全部',
                style: TextStyle(fontSize: 11.5, color: colors.textTertiary),
              ),
              const SizedBox(width: 2),
              Icon(
                Icons.chevron_right_rounded,
                size: 16,
                color: colors.textTertiary,
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        // 横向滚动用 Row 包一层，让卡片按内容取高；固定 148 / 226 在大字号
        // 下会把两行文字挤到卡片外面。
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          physics: const BouncingScrollPhysics(),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var index = 0; index < section.films.length; index++) ...[
                if (index > 0) const SizedBox(width: 12),
                _card(section.films[index]),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
