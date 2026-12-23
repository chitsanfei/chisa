import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/glass/glass_surface.dart';
import '../../../core/glass/glass_tokens.dart';
import '../../../core/i18n/app_strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/providers/download_providers.dart';
import '../../../data/providers/storage_usage_providers.dart';
import '../../../domain/entities/download_entry.dart';
import '../../../shared/widgets/ambient_background.dart';
import '../../../shared/widgets/circle_icon_button.dart';
import 'download_tile.dart';

/// 下载与离线缓存管理：存储占用、缓存清理、已完成批量清理与单项管理。
class DownloadManagerPage extends ConsumerWidget {
  const DownloadManagerPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final strings = AppStrings.of(context);
    final downloads = ref.watch(downloadsProvider);
    final usage = ref.watch(storageUsageProvider).value ?? const StorageUsage();

    ref.listen<AsyncValue<List<DownloadEntry>>>(downloadsProvider, (
      previous,
      next,
    ) {
      final before = previous?.value;
      final after = next.value;
      if (before == null || after == null) return;
      if (_downloadsSignature(before) != _downloadsSignature(after)) {
        ref.invalidate(storageUsageProvider);
      }
    });

    final entries = downloads.value ?? const <DownloadEntry>[];
    final completedCount = entries.where((entry) => entry.isCompleted).length;

    return Scaffold(
      backgroundColor: colors.background,
      body: Stack(
        children: [
          const Positioned.fill(child: AmbientBackground()),
          SafeArea(
            bottom: false,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 36),
              physics: const BouncingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics(),
              ),
              children: [
                Row(
                  children: [
                    CircleIconButton(
                      icon: Icons.arrow_back_rounded,
                      semanticLabel: strings.downloadsManagerTitle,
                      onTap: () {
                        if (context.canPop()) {
                          context.pop();
                        } else {
                          context.go('/library');
                        }
                      },
                      size: 40,
                      background: colors.cardSurface,
                      border: colors.cardBorder,
                      foreground: colors.textPrimary,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            strings.downloadsManagerTitle,
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.2,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            strings.downloadsManagerHint,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: colors.textTertiary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Text(
                  strings.storageUsageTitle,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.4,
                    color: colors.textSecondary,
                  ),
                ),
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
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: colors.accent.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              Icons.storage_rounded,
                              size: 19,
                              color: colors.accentSoft,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              strings.storageTotal,
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Text(
                            _formatBytes(usage.total),
                            key: const Key('storage-total-value'),
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Divider(color: colors.cardBorder),
                      const SizedBox(height: 12),
                      _UsageRow(
                        icon: Icons.image_outlined,
                        label: strings.imageCache,
                        hint: strings.imageCacheHint,
                        value: _formatBytes(usage.imageBytes),
                        valueKey: const Key('storage-image-value'),
                      ),
                      const SizedBox(height: 12),
                      _UsageRow(
                        icon: Icons.dns_outlined,
                        label: strings.responseCache,
                        hint: strings.responseCacheHint,
                        value: _formatBytes(usage.responseBytes),
                        valueKey: const Key('storage-response-value'),
                      ),
                      const SizedBox(height: 12),
                      _UsageRow(
                        icon: Icons.download_for_offline_outlined,
                        label: strings.offlineDownloads,
                        hint: strings.downloadsFilesHint,
                        value: _formatBytes(usage.downloadBytes),
                        valueKey: const Key('storage-downloads-value'),
                      ),
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          key: const Key('downloads-manager-clear-caches'),
                          onPressed: () => _confirmClearCaches(context, ref),
                          icon: const Icon(
                            Icons.cleaning_services_rounded,
                            size: 16,
                          ),
                          label: Text(strings.clearCaches),
                          style: TextButton.styleFrom(
                            foregroundColor: colors.accentSoft,
                            textStyle: const TextStyle(fontSize: 11.5),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            strings.offlineDownloads,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.4,
                              color: colors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            strings.downloadsManagerCount(entries.length),
                            style: TextStyle(
                              fontSize: 10.5,
                              color: colors.textTertiary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    TextButton.icon(
                      key: const Key('clear-completed-downloads'),
                      onPressed: completedCount == 0
                          ? null
                          : () => _confirmClearCompleted(context, ref),
                      icon: const Icon(Icons.delete_sweep_rounded, size: 17),
                      label: Text(strings.clearCompletedDownloads),
                      style: TextButton.styleFrom(
                        foregroundColor: colors.accentSoft,
                        disabledForegroundColor: colors.textTertiary,
                        textStyle: const TextStyle(fontSize: 11.5),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                downloads.when(
                  loading: () => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 40),
                    child: Center(
                      child: SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.4,
                          color: colors.accent,
                        ),
                      ),
                    ),
                  ),
                  error: (error, stack) => _EmptyDownloads(strings: strings),
                  data: (items) => items.isEmpty
                      ? _EmptyDownloads(strings: strings)
                      : Column(
                          children: [
                            for (final entry in items)
                              DownloadTile(
                                key: ValueKey('download-tile-${entry.id}'),
                                entry: entry,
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

String _downloadsSignature(List<DownloadEntry> entries) {
  var completedBytes = 0;
  final parts = <String>[];
  for (final entry in entries) {
    if (entry.isCompleted) completedBytes += entry.totalBytes;
    parts.add('${entry.id}:${entry.isCompleted ? 'done' : entry.status.name}');
  }
  parts.sort();
  return '$completedBytes|${parts.join(',')}';
}

Future<void> _confirmClearCaches(BuildContext context, WidgetRef ref) async {
  final strings = AppStrings.of(context);
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      backgroundColor: context.colors.surfaceHigh,
      title: Text(strings.clearCachesTitle),
      content: Text(strings.clearCachesBody),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(strings.cancel),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(strings.clear),
        ),
      ],
    ),
  );
  if (confirmed != true) return;

  try {
    await ref.read(storageCleanerProvider).clearCaches();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(strings.clearDone)));
  } catch (_) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(strings.clearFailed)));
  }
}

Future<void> _confirmClearCompleted(BuildContext context, WidgetRef ref) async {
  final strings = AppStrings.of(context);
  final completedCount = (ref.read(downloadsProvider).value ?? const [])
      .where((entry) => entry.isCompleted)
      .length;
  if (completedCount == 0) return;

  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      backgroundColor: context.colors.surfaceHigh,
      title: Text(strings.clearCompletedTitle),
      content: Text(strings.clearCompletedBody(completedCount)),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(strings.cancel),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(strings.clear),
        ),
      ],
    ),
  );
  if (confirmed != true) return;

  try {
    final removed = await ref
        .read(downloadsProvider.notifier)
        .removeCompleted();
    if (!context.mounted) return;
    ref.invalidate(storageUsageProvider);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(strings.downloadsCleared(removed))),
      );
  } catch (_) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(strings.downloadsClearFailed)));
  }
}

class _UsageRow extends StatelessWidget {
  const _UsageRow({
    required this.icon,
    required this.label,
    required this.hint,
    required this.value,
    required this.valueKey,
  });

  final IconData icon;
  final String label;
  final String hint;
  final String value;
  final Key valueKey;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Row(
      children: [
        Icon(icon, size: 18, color: colors.onGlassSecondary),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                hint,
                style: TextStyle(fontSize: 10, color: colors.textTertiary),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Text(
          value,
          key: valueKey,
          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}

class _EmptyDownloads extends StatelessWidget {
  const _EmptyDownloads({required this.strings});

  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 36, 16, 20),
      child: Column(
        children: [
          Icon(
            Icons.download_for_offline_outlined,
            size: 34,
            color: colors.textTertiary,
          ),
          const SizedBox(height: 14),
          Text(
            strings.emptyDownloadsTitle,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          Text(
            strings.emptyDownloadsBody,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 11.5, color: colors.textTertiary),
          ),
        ],
      ),
    );
  }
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
