import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/glass/glass_surface.dart';
import '../../../core/glass/glass_tokens.dart';
import '../../../core/i18n/app_strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/providers/storage_usage_providers.dart';
import '../../../shared/widgets/glass_pill.dart';
import '../../../shared/widgets/icon_plate.dart';
import '../../../shared/widgets/page_title.dart';
import '../../../shared/widgets/pressable.dart';
import 'widgets/profile_controls.dart';

/// 「我的」一级入口页。
///
/// 这里只保留四个一级入口：觀看統計 / 設定 / 本地快取 / 關於。
/// 外觀、播放、語言、儲存管理都收进各自的二级分组页，避免首页一屏堆满开关。
class ProfilePage extends ConsumerWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppStrings.of(context);
    final usage = ref.watch(storageUsageProvider).value;
    final colors = context.colors;
    final cacheSubtitle = usage == null
        ? strings.localCacheHint
        : '${strings.localCacheUsed(formatBytes(usage.total))}'
              ' · ${strings.localCacheHint}';

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        children: [
          PageTitle(strings.profileTitle),
          const SizedBox(height: 18),
          GlassSurface(
            material: GlassMaterial.thin,
            backdrop: false,
            radius: 24,
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [colors.accent, const Color(0xFF7A3E86)],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: colors.accent.withValues(alpha: 0.30),
                        blurRadius: 18,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: const Center(
                    child: Text(
                      'c',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'chisa',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        strings.localModeHint,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: colors.textTertiary,
                        ),
                      ),
                    ],
                  ),
                ),
                const GlassPill(label: '18+'),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _ProfileEntry(
            entryKey: const Key('watch-stats-entry'),
            icon: Icons.insights_rounded,
            title: strings.watchStatsTitle,
            subtitle: strings.watchStatsHint,
            onTap: () => context.push('/stats'),
          ),
          const SizedBox(height: 10),
          _ProfileEntry(
            entryKey: const Key('settings-entry'),
            icon: Icons.settings_rounded,
            title: strings.settingsTitle,
            subtitle: strings.settingsHint,
            onTap: () => context.push('/profile/settings'),
          ),
          const SizedBox(height: 10),
          _ProfileEntry(
            entryKey: const Key('storage-entry'),
            icon: Icons.folder_open_rounded,
            title: strings.localCacheTitle,
            subtitle: cacheSubtitle,
            onTap: () => context.push('/profile/storage'),
          ),
          const SizedBox(height: 10),
          _ProfileEntry(
            entryKey: const Key('about-page-entry'),
            icon: Icons.info_outline_rounded,
            title: strings.aboutTitle,
            subtitle: strings.aboutHint,
            onTap: () => context.push('/about'),
          ),
          const SizedBox(height: 20),
          Center(
            child: Text(
              'chisa · ${strings.tagline}',
              style: TextStyle(
                fontSize: 10,
                letterSpacing: 0.8,
                color: colors.textTertiary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileEntry extends StatelessWidget {
  const _ProfileEntry({
    required this.entryKey,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final Key entryKey;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Pressable(
      key: entryKey,
      onTap: onTap,
      scale: 0.98,
      semanticLabel: title,
      semanticHint: subtitle,
      excludeChildSemantics: true,
      child: GlassSurface(
        material: GlassMaterial.thin,
        backdrop: false,
        radius: 24,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        child: Row(
          children: [
            IconPlate(
              icon: icon,
              size: 36,
              iconSize: 18,
              borderRadius: BorderRadius.circular(12),
              iconColor: colors.onGlassSecondary,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10.5,
                      color: colors.textTertiary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: colors.textTertiary,
            ),
          ],
        ),
      ),
    );
  }
}
