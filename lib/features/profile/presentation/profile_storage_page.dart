import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/glass/glass_surface.dart';
import '../../../core/glass/glass_tokens.dart';
import '../../../core/i18n/app_strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/providers/download_providers.dart';
import '../../../data/providers/storage_usage_providers.dart';
import '../../../shared/widgets/ambient_background.dart';
import '../../../shared/widgets/page_title.dart';
import 'widgets/profile_controls.dart';

/// 「我的 → 本地快取」：儲存佔用與管理（Wi-Fi 限制、下載管理、清理快取）。
class ProfileStoragePage extends ConsumerWidget {
  const ProfileStoragePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppStrings.of(context);
    final usage = ref.watch(storageUsageProvider).value;
    final wifiOnly = ref.watch(downloadWifiOnlyProvider);
    final colors = context.colors;
    final cacheItems = ref.read(storageCleanerProvider);

    Future<void> clearCaches() async {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          backgroundColor: colors.surfaceHigh,
          title: Text(strings.clearCachesTitle),
          content: Text(strings.clearCachesBody),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(strings.cancel),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(strings.clearCaches),
            ),
          ],
        ),
      );
      if (confirmed != true || !context.mounted) return;
      try {
        await cacheItems.clearCaches();
        if (!context.mounted) return;
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(strings.clearDone)));
      } catch (_) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(strings.clearFailed)));
      }
    }

    return Scaffold(
      backgroundColor: colors.background,
      body: Stack(
        children: [
          const Positioned.fill(child: AmbientBackground()),
          SafeArea(
            bottom: false,
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                16,
                10,
                16,
                subpageBottomPadding(context),
              ),
              physics: const BouncingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics(),
              ),
              children: [
                SubpageHeader(
                  title: strings.localCacheTitle,
                  subtitle: strings.localCacheHint,
                  onBack: () {
                    if (context.canPop()) {
                      context.pop();
                    } else {
                      context.go('/profile');
                    }
                  },
                ),
                const SizedBox(height: 20),
                SectionLabel(strings.storageUsageTitle),
                const SizedBox(height: 10),
                GlassSurface(
                  material: GlassMaterial.thin,
                  backdrop: false,
                  radius: 24,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Text(
                            strings.storageTotal,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            formatBytes(usage?.total ?? 0),
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: colors.accent,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Divider(color: colors.cardBorder),
                      const SizedBox(height: 14),
                      StorageRow(
                        icon: Icons.image_outlined,
                        label: strings.imageCache,
                        hint: strings.imageCacheHint,
                        value: formatBytes(usage?.imageBytes ?? 0),
                      ),
                      const SizedBox(height: 14),
                      StorageRow(
                        icon: Icons.cloud_outlined,
                        label: strings.responseCache,
                        hint: strings.responseCacheHint,
                        value: formatBytes(usage?.responseBytes ?? 0),
                      ),
                      const SizedBox(height: 14),
                      StorageRow(
                        icon: Icons.download_outlined,
                        label: strings.offlineDownloads,
                        hint: strings.offlineDownloadsHint,
                        value: formatBytes(usage?.downloadBytes ?? 0),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                SectionLabel(strings.storageManageSection),
                const SizedBox(height: 10),
                GlassSurface(
                  material: GlassMaterial.thin,
                  backdrop: false,
                  radius: 24,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SettingsRow(
                        icon: Icons.wifi_rounded,
                        title: strings.wifiOnly,
                        subtitle: strings.wifiOnlyHint,
                        trailing: Switch(
                          key: const ValueKey('wifi-only-switch'),
                          value: wifiOnly,
                          onChanged: ref
                              .read(downloadWifiOnlyProvider.notifier)
                              .setEnabled,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Divider(color: colors.cardBorder),
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          key: const ValueKey('profile-manage-downloads'),
                          onPressed: () => context.push('/downloads'),
                          icon: const Icon(Icons.folder_open_rounded, size: 18),
                          label: Text(strings.manageDownloads),
                        ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          key: const ValueKey('profile-clear-caches'),
                          onPressed: clearCaches,
                          icon: const Icon(
                            Icons.cleaning_services_rounded,
                            size: 18,
                          ),
                          label: Text(strings.clearCaches),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
