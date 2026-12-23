import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/glass/glass_surface.dart';
import '../../core/glass/glass_tokens.dart';
import '../../core/i18n/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../data/providers/download_providers.dart';
import '../../domain/entities/download_entry.dart';
import 'pressable.dart';

/// 前台下载进度条：队列里有进行中 / 排队任务时浮在底部导航上方。
class DownloadProgressBanner extends ConsumerWidget {
  const DownloadProgressBanner({super.key, this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final downloads = ref.watch(downloadsProvider).value;
    DownloadEntry? active;
    if (downloads != null) {
      for (final entry in downloads) {
        if (entry.status == DownloadStatus.downloading) {
          active = entry;
          break;
        }
        if (entry.status == DownloadStatus.queued && active == null) {
          active = entry;
        }
      }
    }
    if (active == null) return const SizedBox.shrink();
    final entry = active;
    final colors = context.colors;
    final strings = AppStrings.of(context);
    final percent = entry.totalBytes > 0
        ? (entry.bytesReceived * 100 ~/ entry.totalBytes).clamp(0, 100)
        : null;
    final status = switch (entry.status) {
      DownloadStatus.queued => strings.downloadQueuedStatus,
      _ when percent != null => strings.downloadProgressStatus(percent),
      _ => strings.downloadRunningStatus,
    };

    return Pressable(
      key: const Key('download-progress-banner'),
      onTap: onTap,
      scale: 0.98,
      semanticLabel:
          '${strings.downloadNotificationTitle} · ${entry.film.title} · $status',
      excludeChildSemantics: true,
      child: GlassSurface(
        material: GlassMaterial.thin,
        radius: 18,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        child: Row(
          children: [
            SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                value: entry.totalBytes > 0 ? entry.progress : null,
                strokeWidth: 2,
                color: colors.accent,
                backgroundColor: colors.cardBorder,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    entry.film.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: colors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    status,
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
            const SizedBox(width: 8),
            Icon(
              Icons.download_rounded,
              size: 16,
              color: colors.onGlassSecondary,
            ),
          ],
        ),
      ),
    );
  }
}
