import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/glass/glass_surface.dart';
import '../../../../core/glass/glass_tokens.dart';
import '../../../../core/i18n/app_strings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/skeleton.dart';

class LibraryEmptySliver extends StatelessWidget {
  const LibraryEmptySliver({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      sliver: SliverToBoxAdapter(child: Center(child: child)),
    );
  }
}

class LibraryLoadingSliver extends StatelessWidget {
  const LibraryLoadingSliver({super.key});

  @override
  Widget build(BuildContext context) {
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      sliver: SliverList.builder(
        itemCount: 3,
        itemBuilder: (context, index) => const Padding(
          padding: EdgeInsets.only(bottom: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SkeletonBox(width: 84, height: 112, radius: 12),
              SizedBox(width: 12),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SkeletonBox(height: 13, radius: 6),
                      SizedBox(height: 8),
                      FractionallySizedBox(
                        widthFactor: 0.6,
                        child: SkeletonBox(height: 11, radius: 5),
                      ),
                      SizedBox(height: 10),
                      SkeletonBox(width: 120, height: 9, radius: 4),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class EmptyFavorites extends StatelessWidget {
  const EmptyFavorites({super.key});

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return _EmptyCard(
      icon: Icons.favorite_outline_rounded,
      title: strings.emptyFavoritesTitle,
      body: strings.emptyFavoritesBody,
      actionLabel: strings.emptyLibraryAction,
      onAction: () => context.go('/'),
    );
  }
}

class EmptyHistory extends StatelessWidget {
  const EmptyHistory({super.key});

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return _EmptyCard(
      icon: Icons.history_rounded,
      title: strings.emptyHistoryTitle,
      body: strings.emptyHistoryBody,
      actionLabel: strings.emptyLibraryAction,
      onAction: () => context.go('/'),
    );
  }
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard({
    required this.icon,
    required this.title,
    required this.body,
    required this.actionLabel,
    required this.onAction,
  });

  final IconData icon;
  final String title;
  final String body;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return GlassSurface(
      material: GlassMaterial.thin,
      radius: 26,
      padding: const EdgeInsets.fromLTRB(28, 30, 28, 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: colors.accent.withValues(alpha: 0.14),
              border: Border.all(color: colors.accent.withValues(alpha: 0.30)),
            ),
            child: Icon(icon, color: colors.accentSoft),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            body,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              height: 1.5,
              color: colors.textSecondary,
            ),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: onAction,
            style: FilledButton.styleFrom(
              backgroundColor: colors.accent,
              foregroundColor: colors.onAccent,
              textStyle: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
              shape: const StadiumBorder(),
            ),
            child: Text(actionLabel),
          ),
        ],
      ),
    );
  }
}
