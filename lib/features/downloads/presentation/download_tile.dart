import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/providers/download_providers.dart';
import '../../../data/providers/storage_usage_providers.dart';
import '../../../domain/entities/download_entry.dart';
import '../../../shared/widgets/circle_icon_button.dart';
import '../../../shared/widgets/film_artwork.dart';
import '../../../shared/widgets/pressable.dart';

class DownloadTile extends ConsumerWidget {
  const DownloadTile({super.key, required this.entry});

  final DownloadEntry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final film = entry.film;
    final notifier = ref.read(downloadsProvider.notifier);

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Pressable(
        onTap: () {
          if (entry.isCompleted) {
            context.push('/watch/${film.id}/play');
          } else if (entry.isActive) {
            notifier.pause(film.id);
          } else if (entry.status == DownloadStatus.failed) {
            notifier.retry(film.id);
          } else {
            notifier.resume(film.id);
          }
        },
        scale: 0.985,
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: colors.cardSurface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: colors.cardBorder),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 84,
                child: AspectRatio(
                  aspectRatio: 3 / 4,
                  child: FilmArtwork(
                    film: film,
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        film.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13.5,
                          height: 1.35,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 7),
                      Text(
                        '${entry.quality > 0 ? '${entry.quality}p' : 'MP4'} · '
                        '${_statusLabel(entry)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10.5,
                          color: entry.error == null
                              ? colors.textSecondary
                              : colors.accentSoft,
                        ),
                      ),
                      if (!entry.isCompleted) ...[
                        const SizedBox(height: 8),
                        LinearProgressIndicator(
                          value: entry.totalBytes > 0 ? entry.progress : null,
                          minHeight: 3,
                          backgroundColor: colors.cardBorder,
                          color: colors.accent,
                        ),
                        const SizedBox(height: 5),
                        Text(
                          _progressLabel(entry),
                          style: TextStyle(
                            fontSize: 9.5,
                            color: colors.textTertiary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Column(
                children: [
                  CircleIconButton(
                    key: ValueKey('download-action-${film.id}'),
                    icon: entry.isCompleted
                        ? Icons.play_arrow_rounded
                        : entry.isActive
                        ? Icons.pause_rounded
                        : entry.status == DownloadStatus.failed
                        ? Icons.refresh_rounded
                        : Icons.play_arrow_rounded,
                    semanticLabel: entry.isCompleted
                        ? '离线播放'
                        : entry.isActive
                        ? '暂停下载'
                        : entry.status == DownloadStatus.failed
                        ? '重试下载'
                        : '继续下载',
                    size: 32,
                    iconSize: 16,
                    background: colors.cardSurface,
                    border: colors.cardBorder,
                    foreground: colors.onGlassSecondary,
                    onTap: () {
                      if (entry.isCompleted) {
                        context.push('/watch/${film.id}/play');
                      } else if (entry.isActive) {
                        notifier.pause(film.id);
                      } else if (entry.status == DownloadStatus.failed) {
                        notifier.retry(film.id);
                      } else {
                        notifier.resume(film.id);
                      }
                    },
                  ),
                  const SizedBox(height: 6),
                  CircleIconButton(
                    key: ValueKey('download-remove-${film.id}'),
                    icon: Icons.delete_outline_rounded,
                    semanticLabel: '删除下载',
                    size: 32,
                    iconSize: 16,
                    background: colors.cardSurface,
                    border: colors.cardBorder,
                    foreground: colors.textTertiary,
                    onTap: () async {
                      await notifier.remove(film.id);
                      if (context.mounted) {
                        ref.invalidate(storageUsageProvider);
                      }
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _statusLabel(DownloadEntry entry) {
  return switch (entry.status) {
    DownloadStatus.queued => '排队中',
    DownloadStatus.downloading => '下载中 ${(entry.progress * 100).round()}%',
    DownloadStatus.paused => '已暂停',
    DownloadStatus.completed => '已下载',
    DownloadStatus.failed => entry.error ?? '下载失败',
  };
}

String _progressLabel(DownloadEntry entry) {
  final received = _formatBytes(entry.bytesReceived);
  final total = entry.totalBytes > 0 ? _formatBytes(entry.totalBytes) : '未知大小';
  return '$received / $total';
}

String _formatBytes(int bytes) {
  if (bytes <= 0) return '0 B';
  const units = ['B', 'KB', 'MB', 'GB'];
  var value = bytes.toDouble();
  var unit = 0;
  while (value >= 1024 && unit < units.length - 1) {
    value /= 1024;
    unit++;
  }
  final digits = value >= 100 || unit == 0 ? 0 : 1;
  return '${value.toStringAsFixed(digits)} ${units[unit]}';
}
