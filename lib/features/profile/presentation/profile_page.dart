import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/app_info/app_info.dart';
import '../../../core/glass/glass_settings.dart';
import '../../../core/glass/glass_surface.dart';
import '../../../core/glass/glass_tokens.dart';
import '../../../core/i18n/app_strings.dart';
import '../../../core/i18n/language_settings.dart';
import '../../../core/settings/playback_settings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/theme_appearance.dart';
import '../../../core/theme/theme_mode_controller.dart';
import '../../../data/providers/download_providers.dart';
import '../../../data/providers/storage_usage_providers.dart';
import '../../../shared/widgets/glass_pill.dart';
import '../../../shared/widgets/icon_plate.dart';
import '../../../shared/widgets/pressable.dart';
import 'widgets/glass_lab.dart';

class ProfilePage extends ConsumerWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(glassSettingsProvider);
    final notifier = ref.read(glassSettingsProvider.notifier);
    final playback = ref.watch(playbackSettingsProvider);
    final playbackNotifier = ref.read(playbackSettingsProvider.notifier);
    final themeMode = ref.watch(appThemeModeProvider);
    final themeNotifier = ref.read(appThemeModeProvider.notifier);
    final appearance = ref.watch(themeAppearanceProvider);
    final appearanceNotifier = ref.read(themeAppearanceProvider.notifier);
    final language = ref.watch(appLanguageProvider);
    final languageNotifier = ref.read(appLanguageProvider.notifier);
    final strings = AppStrings.of(context);
    final version =
        ref.watch(appInfoProvider).asData?.value.label ?? strings.loading;
    final usage = ref.watch(storageUsageProvider).value;
    final wifiOnly = ref.watch(downloadWifiOnlyProvider);
    final wifiNotifier = ref.read(downloadWifiOnlyProvider.notifier);
    final colors = context.colors;

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 130),
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        children: [
          Text(
            strings.profileTitle,
            style: const TextStyle(
              fontSize: 34,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.8,
            ),
          ),
          const SizedBox(height: 20),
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
          Pressable(
            key: const Key('watch-stats-entry'),
            onTap: () => context.push('/stats'),
            semanticLabel: strings.watchStatsTitle,
            semanticHint: strings.watchStatsHint,
            excludeChildSemantics: true,
            child: GlassSurface(
              material: GlassMaterial.thin,
              backdrop: false,
              radius: 24,
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  IconPlate(
                    icon: Icons.insights_rounded,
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
                          strings.watchStatsTitle,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          strings.watchStatsHint,
                          style: TextStyle(
                            fontSize: 10.5,
                            color: colors.textTertiary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded, color: colors.textTertiary),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          _SectionLabel(strings.languageSection),
          const SizedBox(height: 10),
          GlassSurface(
            material: GlassMaterial.thin,
            backdrop: false,
            radius: 24,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    IconPlate(
                      icon: Icons.translate_rounded,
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
                            strings.languageSection,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            strings.languageHint,
                            style: TextStyle(
                              fontSize: 10.5,
                              color: colors.textTertiary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final option in AppLanguage.values)
                      _ChoiceChip(
                        label: option.nativeName,
                        selected: language == option,
                        onTap: () => languageNotifier.setLanguage(option),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          _SectionLabel(strings.appearanceSection),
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
                    IconPlate(
                      icon: Icons.brightness_6_rounded,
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
                            strings.themeLabel,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            _themeModeLabel(strings, themeMode),
                            style: TextStyle(
                              fontSize: 10.5,
                              color: colors.textTertiary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerRight,
                  child: _ThemeModeSwitch(
                    value: themeMode,
                    onChanged: (mode) => themeNotifier.setMode(mode),
                  ),
                ),
                const SizedBox(height: 14),
                Divider(color: colors.cardBorder),
                const SizedBox(height: 10),
                Row(
                  children: [
                    IconPlate(
                      icon: Icons.nightlight_round,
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
                            strings.amoledTheme,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            strings.amoledThemeHint,
                            style: TextStyle(
                              fontSize: 10.5,
                              color: colors.textTertiary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Switch(
                      key: const ValueKey('amoled-theme-switch'),
                      value: appearance.amoledBlack,
                      onChanged: appearanceNotifier.setAmoledBlack,
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Divider(color: colors.cardBorder),
                const SizedBox(height: 10),
                Row(
                  children: [
                    IconPlate(
                      icon: Icons.palette_rounded,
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
                            strings.dynamicColor,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            strings.dynamicColorHint,
                            style: TextStyle(
                              fontSize: 10.5,
                              color: colors.textTertiary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Switch(
                      key: const ValueKey('dynamic-color-switch'),
                      value: appearance.dynamicColor,
                      onChanged: appearanceNotifier.setDynamicColor,
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Divider(color: colors.cardBorder),
                const SizedBox(height: 10),
                Row(
                  children: [
                    IconPlate(
                      icon: Icons.blur_on_rounded,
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
                            strings.glassLabel,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            strings.glassHint,
                            style: TextStyle(
                              fontSize: 10.5,
                              color: colors.textTertiary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    _PresetSwitch(
                      value: settings.preset,
                      onChanged: notifier.setPreset,
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Divider(color: colors.cardBorder),
                const SizedBox(height: 10),
                Row(
                  children: [
                    IconPlate(
                      icon: Icons.contrast_rounded,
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
                            strings.reduceTransparency,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            strings.reduceTransparencyHint,
                            style: TextStyle(
                              fontSize: 10.5,
                              color: colors.textTertiary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Switch(
                      value: settings.reduceTransparency,
                      onChanged: notifier.setReduceTransparency,
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Divider(color: colors.cardBorder),
                const SizedBox(height: 10),
                const GlassLab(),
              ],
            ),
          ),
          const SizedBox(height: 24),
          _SectionLabel(strings.playbackSection),
          const SizedBox(height: 10),
          GlassSurface(
            material: GlassMaterial.thin,
            backdrop: false,
            radius: 24,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    IconPlate(
                      icon: Icons.high_quality_rounded,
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
                            strings.defaultQuality,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            playback.preferredQuality == null
                                ? strings.qualityAutoHint
                                : strings.qualityPreferredHint(
                                    playback.preferredQuality!,
                                  ),
                            style: TextStyle(
                              fontSize: 10.5,
                              color: colors.textTertiary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _ChoiceChip(
                      label: strings.qualityAuto,
                      selected: playback.preferredQuality == null,
                      onTap: () => playbackNotifier.setPreferredQuality(null),
                    ),
                    for (final quality in const [720, 1080])
                      _ChoiceChip(
                        label: '${quality}P',
                        selected: playback.preferredQuality == quality,
                        onTap: () =>
                            playbackNotifier.setPreferredQuality(quality),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                Divider(color: colors.cardBorder),
                const SizedBox(height: 10),
                Row(
                  children: [
                    IconPlate(
                      icon: Icons.speed_rounded,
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
                            strings.defaultSpeed,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            strings.speedHint(_formatSpeed(playback.speed)),
                            style: TextStyle(
                              fontSize: 10.5,
                              color: colors.textTertiary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final speed in const [0.75, 1.0, 1.25, 1.5, 2.0])
                      _ChoiceChip(
                        label: '${_formatSpeed(speed)}x',
                        selected: (playback.speed - speed).abs() < 0.01,
                        onTap: () => playbackNotifier.setSpeed(speed),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                Divider(color: colors.cardBorder),
                const SizedBox(height: 10),
                Row(
                  children: [
                    IconPlate(
                      icon: Icons.skip_next_rounded,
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
                            strings.skipIntroLabel,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            strings.skipIntroHint,
                            style: TextStyle(
                              fontSize: 10.5,
                              color: colors.textTertiary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final seconds in const [0, 5, 10, 15])
                      _ChoiceChip(
                        key: ValueKey('intro-skip-$seconds'),
                        label: seconds == 0
                            ? strings.skipOff
                            : strings.skipSecondsValue(seconds),
                        selected: playback.introSkipSeconds == seconds,
                        onTap: () =>
                            playbackNotifier.setIntroSkipSeconds(seconds),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    IconPlate(
                      icon: Icons.skip_previous_rounded,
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
                            strings.skipOutroLabel,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            strings.skipOutroHint,
                            style: TextStyle(
                              fontSize: 10.5,
                              color: colors.textTertiary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final seconds in const [0, 10, 20, 30])
                      _ChoiceChip(
                        key: ValueKey('outro-skip-$seconds'),
                        label: seconds == 0
                            ? strings.skipOff
                            : strings.skipSecondsValue(seconds),
                        selected: playback.outroSkipSeconds == seconds,
                        onTap: () =>
                            playbackNotifier.setOutroSkipSeconds(seconds),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          _SectionLabel(strings.storageSection),
          const SizedBox(height: 10),
          GlassSurface(
            material: GlassMaterial.thin,
            backdrop: false,
            radius: 24,
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                _StorageRow(
                  icon: Icons.image_outlined,
                  label: strings.imageCache,
                  hint: strings.imageCacheHint,
                  value: _formatBytes(usage?.imageBytes ?? 0),
                ),
                const SizedBox(height: 12),
                _StorageRow(
                  icon: Icons.dns_outlined,
                  label: strings.responseCache,
                  hint: strings.responseCacheHint,
                  value: _formatBytes(usage?.responseBytes ?? 0),
                ),
                const SizedBox(height: 12),
                _StorageRow(
                  icon: Icons.download_for_offline_outlined,
                  label: strings.offlineDownloads,
                  hint: strings.offlineDownloadsHint,
                  value: _formatBytes(usage?.downloadBytes ?? 0),
                ),
                const SizedBox(height: 14),
                Divider(color: colors.cardBorder),
                const SizedBox(height: 10),
                Row(
                  children: [
                    IconPlate(
                      icon: Icons.wifi_rounded,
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
                            strings.wifiOnly,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            strings.wifiOnlyHint,
                            style: TextStyle(
                              fontSize: 10.5,
                              color: colors.textTertiary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Switch(value: wifiOnly, onChanged: wifiNotifier.setEnabled),
                  ],
                ),
                const SizedBox(height: 6),
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 2,
                  runSpacing: 0,
                  children: [
                    TextButton.icon(
                      key: const Key('profile-manage-downloads'),
                      onPressed: () => context.push('/downloads'),
                      icon: const Icon(Icons.tune_rounded, size: 16),
                      label: Text(strings.manageDownloads),
                      style: TextButton.styleFrom(
                        foregroundColor: colors.onGlassSecondary,
                        textStyle: const TextStyle(fontSize: 11.5),
                      ),
                    ),
                    TextButton.icon(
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
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          _SectionLabel(strings.aboutSection),
          const SizedBox(height: 10),
          GlassSurface(
            material: GlassMaterial.thin,
            backdrop: false,
            radius: 24,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
            child: Column(
              children: [
                _InfoRow(label: strings.versionLabel, value: version),
                const SizedBox(height: 12),
                _InfoRow(
                  label: strings.natureLabel,
                  value: strings.natureValue,
                ),
                const SizedBox(height: 12),
                _InfoRow(
                  label: strings.contentLabel,
                  value: strings.contentValue,
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Pressable(
            key: const Key('about-page-entry'),
            onTap: () => context.push('/about'),
            scale: 0.98,
            semanticLabel: strings.aboutTitle,
            semanticHint: strings.aboutHint,
            excludeChildSemantics: true,
            child: GlassSurface(
              material: GlassMaterial.thin,
              backdrop: false,
              radius: 24,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  const IconPlate(
                    icon: Icons.info_outline_rounded,
                    size: 36,
                    iconSize: 18,
                    borderRadius: BorderRadius.all(Radius.circular(12)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          strings.aboutTitle,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          strings.aboutHint,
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
          ),
          const SizedBox(height: 18),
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

class _StorageRow extends StatelessWidget {
  const _StorageRow({
    required this.icon,
    required this.label,
    required this.hint,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String hint;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Row(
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
                label,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                hint,
                style: TextStyle(fontSize: 10.5, color: colors.textTertiary),
              ),
            ],
          ),
        ),
        Text(
          value,
          style: TextStyle(fontSize: 12, color: colors.textSecondary),
        ),
      ],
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

String _themeModeLabel(AppStrings strings, ThemeMode mode) {
  return switch (mode) {
    ThemeMode.dark => strings.themeDark,
    ThemeMode.light => strings.themeLight,
    ThemeMode.system => strings.themeSystem,
  };
}

String _formatSpeed(double speed) {
  return speed == speed.roundToDouble()
      ? speed.toStringAsFixed(0)
      : speed.toStringAsFixed(2).replaceFirst(RegExp(r'0$'), '');
}

class _ChoiceChip extends StatelessWidget {
  const _ChoiceChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Pressable(
      onTap: onTap,
      scale: 0.95,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          color: selected
              ? colors.accent.withValues(alpha: 0.32)
              : colors.cardSurface,
          border: Border.all(
            color: selected
                ? colors.accent.withValues(alpha: 0.35)
                : colors.cardBorder,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? colors.textPrimary : colors.onGlassSecondary,
          ),
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 6),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          letterSpacing: 1.4,
          color: context.colors.textTertiary,
        ),
      ),
    );
  }
}

class _ThemeModeSwitch extends StatelessWidget {
  const _ThemeModeSwitch({required this.value, required this.onChanged});

  final ThemeMode value;
  final ValueChanged<ThemeMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final strings = AppStrings.of(context);
    final options = [
      (mode: ThemeMode.system, label: strings.themeSystemShort),
      (mode: ThemeMode.light, label: strings.themeLightShort),
      (mode: ThemeMode.dark, label: strings.themeDarkShort),
    ];

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: colors.cardSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.cardBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final option in options)
            _Option(
              label: option.label,
              selected: value == option.mode,
              onTap: () => onChanged(option.mode),
            ),
        ],
      ),
    );
  }
}

class _PresetSwitch extends StatelessWidget {
  const _PresetSwitch({required this.value, required this.onChanged});

  final GlassPreset value;
  final ValueChanged<GlassPreset> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final strings = AppStrings.of(context);

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: colors.cardSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.cardBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _Option(
            label: strings.presetRestrained,
            selected: value == GlassPreset.restrained,
            onTap: () => onChanged(GlassPreset.restrained),
          ),
          _Option(
            label: strings.presetJelly,
            selected: value == GlassPreset.jelly,
            onTap: () => onChanged(GlassPreset.jelly),
          ),
        ],
      ),
    );
  }
}

class _Option extends StatelessWidget {
  const _Option({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Pressable(
      onTap: onTap,
      scale: 0.94,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(13),
          color: selected
              ? colors.accent.withValues(alpha: 0.32)
              : Colors.transparent,
          border: Border.all(
            color: selected
                ? colors.accent.withValues(alpha: 0.35)
                : Colors.transparent,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? colors.textPrimary : colors.onGlassSecondary,
          ),
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Row(
      children: [
        Text(label, style: TextStyle(fontSize: 12, color: colors.textTertiary)),
        const Spacer(),
        Text(
          value,
          style: TextStyle(fontSize: 12, color: colors.textSecondary),
        ),
      ],
    );
  }
}
