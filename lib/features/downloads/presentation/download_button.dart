import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/motion/app_motion.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/providers/download_providers.dart';
import '../../../domain/entities/download_entry.dart';
import '../../../domain/entities/film.dart';
import '../../../domain/entities/stream_source.dart';
import '../../../shared/widgets/pressable.dart';

/// 详情页的离线下载按钮。下载中显示进度，完成后可离线播放。
class DownloadButton extends ConsumerWidget {
  const DownloadButton({
    super.key,
    required this.film,
    required this.sources,
    this.size = 50,
  });

  final Film film;
  final List<StreamSource> sources;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entry = ref.watch(
      downloadsProvider.select((value) {
        for (final item in value.value ?? const <DownloadEntry>[]) {
          if (item.id == film.id) return item;
        }
        return null;
      }),
    );
    final colors = context.colors;

    return Pressable(
      onTap: () => _showSheet(context, ref, entry),
      child: Semantics(
        button: true,
        label: entry?.isCompleted ?? false ? '已下载' : '下载',
        child: AnimatedContainer(
          duration: AppMotion.normalOf(context),
          curve: AppMotion.standard,
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: (entry?.isCompleted ?? false)
                ? colors.accent.withValues(alpha: 0.18)
                : Colors.black.withValues(alpha: 0.35),
            border: Border.all(
              color: (entry?.isCompleted ?? false)
                  ? colors.accent.withValues(alpha: 0.55)
                  : Colors.white.withValues(alpha: 0.16),
            ),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Icon(
                switch (entry?.status) {
                  DownloadStatus.completed => Icons.download_done_rounded,
                  DownloadStatus.failed => Icons.error_outline_rounded,
                  _ => Icons.download_rounded,
                },
                size: size * 0.46,
                color: (entry?.isCompleted ?? false)
                    ? colors.accentSoft
                    : Colors.white.withValues(alpha: 0.88),
              ),
              if (entry != null &&
                  (entry.status == DownloadStatus.downloading ||
                      entry.status == DownloadStatus.queued))
                SizedBox(
                  width: size * 0.86,
                  height: size * 0.86,
                  child: CircularProgressIndicator(
                    value: entry.totalBytes > 0 ? entry.progress : null,
                    strokeWidth: 2,
                    color: colors.accent,
                    backgroundColor: Colors.white.withValues(alpha: 0.16),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showSheet(
    BuildContext context,
    WidgetRef ref,
    DownloadEntry? entry,
  ) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: context.colors.surfaceHigh,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
            child: entry == null
                ? _SourceList(
                    film: film,
                    sources: sources,
                    onSelected: (source) async {
                      Navigator.of(sheetContext).pop();
                      await ref
                          .read(downloadsProvider.notifier)
                          .enqueue(film, source);
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context)
                        ..hideCurrentSnackBar()
                        ..showSnackBar(
                          const SnackBar(content: Text('已加入下载队列')),
                        );
                    },
                  )
                : _EntryActions(
                    film: film,
                    entry: entry,
                    onPause: () async {
                      Navigator.of(sheetContext).pop();
                      await ref.read(downloadsProvider.notifier).pause(film.id);
                    },
                    onResume: () async {
                      Navigator.of(sheetContext).pop();
                      final notifier = ref.read(downloadsProvider.notifier);
                      if (entry.status == DownloadStatus.failed) {
                        await notifier.retry(film.id);
                      } else {
                        await notifier.resume(film.id);
                      }
                    },
                    onDelete: () async {
                      Navigator.of(sheetContext).pop();
                      await ref
                          .read(downloadsProvider.notifier)
                          .remove(film.id);
                    },
                    onPlay: () {
                      Navigator.of(sheetContext).pop();
                      context.push('/watch/${film.id}/play');
                    },
                  ),
          ),
        );
      },
    );
  }
}

class _SourceList extends StatelessWidget {
  const _SourceList({
    required this.film,
    required this.sources,
    required this.onSelected,
  });

  final Film film;
  final List<StreamSource> sources;
  final ValueChanged<StreamSource> onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '下载 ${film.title}',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        Text(
          sources.isEmpty ? '当前没有可下载的清晰度' : '选择清晰度，下载后离线也能播放',
          style: TextStyle(fontSize: 11, color: colors.textTertiary),
        ),
        const SizedBox(height: 12),
        for (final source in sources)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              source.isExpired()
                  ? Icons.timer_off_outlined
                  : Icons.download_rounded,
              color: source.isExpired() ? colors.textTertiary : colors.accent,
            ),
            title: Text(source.label),
            subtitle: source.isExpired()
                ? const Text('地址已过期，返回详情页刷新后重试')
                : null,
            enabled: !source.isExpired(),
            onTap: source.isExpired() ? null : () => onSelected(source),
          ),
      ],
    );
  }
}

class _EntryActions extends StatelessWidget {
  const _EntryActions({
    required this.film,
    required this.entry,
    required this.onPause,
    required this.onResume,
    required this.onDelete,
    required this.onPlay,
  });

  final Film film;
  final DownloadEntry entry;
  final VoidCallback onPause;
  final VoidCallback onResume;
  final VoidCallback onDelete;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final completed = entry.isCompleted;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          film.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        if (!completed) ...[
          LinearProgressIndicator(
            value: entry.totalBytes > 0 ? entry.progress : null,
            backgroundColor: colors.cardBorder,
            color: colors.accent,
          ),
          const SizedBox(height: 6),
          Text(
            _statusLine(entry),
            style: TextStyle(fontSize: 11, color: colors.textTertiary),
          ),
        ] else
          Text(
            '已下载 · ${_formatBytes(entry.totalBytes)}',
            style: TextStyle(fontSize: 11, color: colors.textTertiary),
          ),
        if (entry.error != null) ...[
          const SizedBox(height: 6),
          Text(
            entry.error!,
            style: TextStyle(fontSize: 11, color: colors.accentSoft),
          ),
        ],
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            if (completed)
              FilledButton.icon(
                onPressed: onPlay,
                icon: const Icon(Icons.play_arrow_rounded),
                label: const Text('离线播放'),
              )
            else if (entry.status == DownloadStatus.downloading ||
                entry.status == DownloadStatus.queued)
              OutlinedButton.icon(
                onPressed: onPause,
                icon: const Icon(Icons.pause_rounded),
                label: const Text('暂停'),
              )
            else
              FilledButton.icon(
                onPressed: onResume,
                icon: const Icon(Icons.play_arrow_rounded),
                label: Text(
                  entry.status == DownloadStatus.failed ? '重试' : '继续',
                ),
              ),
            TextButton.icon(
              onPressed: onDelete,
              icon: const Icon(Icons.delete_outline_rounded),
              label: const Text('删除下载'),
            ),
          ],
        ),
      ],
    );
  }
}

String _statusLine(DownloadEntry entry) {
  final received = _formatBytes(entry.bytesReceived);
  final total = entry.totalBytes > 0 ? _formatBytes(entry.totalBytes) : '未知大小';
  final status = switch (entry.status) {
    DownloadStatus.queued => '排队中',
    DownloadStatus.downloading => '下载中',
    DownloadStatus.paused => '已暂停',
    DownloadStatus.failed => '下载失败',
    DownloadStatus.completed => '已完成',
  };
  return '$status · $received / $total';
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
