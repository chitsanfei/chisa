import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/motion/app_motion.dart';
import '../../core/theme/app_colors.dart';
import '../../data/providers/favorite_providers.dart';
import '../../domain/entities/film.dart';
import 'pressable.dart';

/// 详情页的收藏按钮（圆形玻璃底）。
class FavoriteButton extends ConsumerWidget {
  const FavoriteButton({super.key, required this.film, this.size = 50});

  final Film film;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active = ref.watch(isFavoriteProvider(film.id));
    final colors = context.colors;

    return Pressable(
      onTap: () => _toggle(context, ref, film, notify: true),
      child: Semantics(
        button: true,
        label: active ? '取消收藏' : '收藏',
        child: AnimatedContainer(
          duration: AppMotion.normalOf(context),
          curve: AppMotion.standard,
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: active
                ? colors.accent.withValues(alpha: 0.18)
                : Colors.black.withValues(alpha: 0.35),
            border: Border.all(
              color: active
                  ? colors.accent.withValues(alpha: 0.55)
                  : Colors.white.withValues(alpha: 0.16),
            ),
          ),
          child: Icon(
            active ? Icons.bookmark_rounded : Icons.bookmark_add_outlined,
            size: size * 0.46,
            color: active
                ? colors.accentSoft
                : Colors.white.withValues(alpha: 0.88),
          ),
        ),
      ),
    );
  }
}

/// 海报卡右上角的紧凑收藏角标。
class FavoriteBadge extends ConsumerWidget {
  const FavoriteBadge({super.key, required this.film});

  final Film film;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active = ref.watch(isFavoriteProvider(film.id));
    final colors = context.colors;

    return Pressable(
      onTap: () => _toggle(context, ref, film, notify: false),
      child: Semantics(
        button: true,
        label: active ? '取消收藏' : '收藏',
        child: AnimatedContainer(
          duration: AppMotion.normalOf(context),
          curve: AppMotion.standard,
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: active
                ? colors.accent.withValues(alpha: 0.85)
                : Colors.black.withValues(alpha: 0.38),
            border: Border.all(
              color: active
                  ? Colors.white.withValues(alpha: 0.28)
                  : Colors.white.withValues(alpha: 0.22),
            ),
          ),
          child: Icon(
            active ? Icons.bookmark_rounded : Icons.bookmark_add_outlined,
            size: 16,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}

Future<void> _toggle(
  BuildContext context,
  WidgetRef ref,
  Film film, {
  required bool notify,
}) async {
  try {
    final added = await ref.read(favoritesProvider.notifier).toggle(film);
    if (!notify || !context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(milliseconds: 1400),
          content: Text(added ? '已加入收藏' : '已取消收藏'),
        ),
      );
  } catch (_) {
    if (!notify || !context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          duration: Duration(milliseconds: 1600),
          content: Text('收藏保存失败，请稍后重试'),
        ),
      );
  }
}
