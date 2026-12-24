import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/glass/glass_settings.dart';
import '../../../core/glass/glass_surface.dart';
import '../../../core/glass/glass_tokens.dart';
import '../../../core/i18n/app_strings.dart';
import '../../../core/i18n/language_settings.dart';
import '../../../core/settings/playback_settings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/theme_appearance.dart';
import '../../../core/theme/theme_mode_controller.dart';
import '../../../shared/widgets/ambient_background.dart';
import '../../../shared/widgets/page_title.dart';
import 'widgets/glass_lab.dart';
import 'widgets/profile_controls.dart';

/// 「我的 → 設定」：按語言 / 外觀 / 播放三组收纳原有全部偏好。
class ProfileSettingsPage extends ConsumerWidget {
  const ProfileSettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(glassSettingsProvider);
    final glassNotifier = ref.read(glassSettingsProvider.notifier);
    final playback = ref.watch(playbackSettingsProvider);
    final playbackNotifier = ref.read(playbackSettingsProvider.notifier);
    final themeMode = ref.watch(appThemeModeProvider);
    final themeNotifier = ref.read(appThemeModeProvider.notifier);
    final appearance = ref.watch(themeAppearanceProvider);
    final appearanceNotifier = ref.read(themeAppearanceProvider.notifier);
    final language = ref.watch(appLanguageProvider);
    final languageNotifier = ref.read(appLanguageProvider.notifier);
    final strings = AppStrings.of(context);
    final colors = context.colors;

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
                  title: strings.settingsTitle,
                  subtitle: strings.settingsHint,
                  onBack: () {
                    if (context.canPop()) {
                      context.pop();
                    } else {
                      context.go('/profile');
                    }
                  },
                ),
                const SizedBox(height: 20),
                SectionLabel(strings.languageSection),
                const SizedBox(height: 10),
                GlassSurface(
                  material: GlassMaterial.thin,
                  backdrop: false,
                  radius: 24,
                  padding: const EdgeInsets.all(16),
                  child: SettingsRow(
                    icon: Icons.translate_rounded,
                    title: strings.languageSection,
                    subtitle: strings.languageHint,
                    below: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final option in AppLanguage.values)
                          ChoiceChipPill(
                            key: ValueKey('language-${option.code}'),
                            label: option.nativeName,
                            selected: language == option,
                            onTap: () => languageNotifier.setLanguage(option),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                SectionLabel(strings.appearanceSection),
                const SizedBox(height: 10),
                GlassSurface(
                  material: GlassMaterial.thin,
                  backdrop: false,
                  radius: 24,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      SettingsRow(
                        icon: Icons.brightness_6_rounded,
                        title: strings.themeLabel,
                        subtitle: themeModeLabel(strings, themeMode),
                        below: Align(
                          alignment: Alignment.centerRight,
                          child: ThemeModeSwitch(
                            value: themeMode,
                            onChanged: (mode) => themeNotifier.setMode(mode),
                          ),
                        ),
                      ),
                      const _CardDivider(),
                      SettingsRow(
                        icon: Icons.nightlight_round,
                        title: strings.amoledTheme,
                        subtitle: strings.amoledThemeHint,
                        trailing: Switch(
                          key: const ValueKey('amoled-theme-switch'),
                          value: appearance.amoledBlack,
                          onChanged: appearanceNotifier.setAmoledBlack,
                        ),
                      ),
                      const _CardDivider(),
                      SettingsRow(
                        icon: Icons.palette_rounded,
                        title: strings.dynamicColor,
                        subtitle: strings.dynamicColorHint,
                        trailing: Switch(
                          key: const ValueKey('dynamic-color-switch'),
                          value: appearance.dynamicColor,
                          onChanged: appearanceNotifier.setDynamicColor,
                        ),
                      ),
                      const _CardDivider(),
                      SettingsRow(
                        icon: Icons.blur_on_rounded,
                        title: strings.glassLabel,
                        subtitle: strings.glassHint,
                        trailing: PresetSwitch(
                          value: settings.preset,
                          onChanged: glassNotifier.setPreset,
                        ),
                      ),
                      const _CardDivider(),
                      SettingsRow(
                        icon: Icons.contrast_rounded,
                        title: strings.reduceTransparency,
                        subtitle: strings.reduceTransparencyHint,
                        trailing: Switch(
                          key: const ValueKey('reduce-transparency-switch'),
                          value: settings.reduceTransparency,
                          onChanged: glassNotifier.setReduceTransparency,
                        ),
                      ),
                      const _CardDivider(),
                      const GlassLab(),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                SectionLabel(strings.playbackSection),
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
                        icon: Icons.high_quality_rounded,
                        title: strings.defaultQuality,
                        subtitle: playback.preferredQuality == null
                            ? strings.qualityAutoHint
                            : strings.qualityPreferredHint(
                                playback.preferredQuality!,
                              ),
                        below: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            ChoiceChipPill(
                              label: strings.qualityAuto,
                              selected: playback.preferredQuality == null,
                              onTap: () =>
                                  playbackNotifier.setPreferredQuality(null),
                            ),
                            for (final quality in const [720, 1080])
                              ChoiceChipPill(
                                label: '${quality}P',
                                selected: playback.preferredQuality == quality,
                                onTap: () => playbackNotifier
                                    .setPreferredQuality(quality),
                              ),
                          ],
                        ),
                      ),
                      const _CardDivider(),
                      SettingsRow(
                        icon: Icons.speed_rounded,
                        title: strings.defaultSpeed,
                        subtitle: strings.speedHint(
                          formatSpeed(playback.speed),
                        ),
                        below: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final speed in const [
                              0.75,
                              1.0,
                              1.25,
                              1.5,
                              2.0,
                            ])
                              ChoiceChipPill(
                                label: '${formatSpeed(speed)}x',
                                selected: (playback.speed - speed).abs() < 0.01,
                                onTap: () => playbackNotifier.setSpeed(speed),
                              ),
                          ],
                        ),
                      ),
                      const _CardDivider(),
                      SettingsRow(
                        icon: Icons.skip_next_rounded,
                        title: strings.skipIntroLabel,
                        subtitle: strings.skipIntroHint,
                        below: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final seconds in const [0, 5, 10, 15])
                              ChoiceChipPill(
                                key: ValueKey('intro-skip-$seconds'),
                                label: seconds == 0
                                    ? strings.skipOff
                                    : strings.skipSecondsValue(seconds),
                                selected: playback.introSkipSeconds == seconds,
                                onTap: () => playbackNotifier
                                    .setIntroSkipSeconds(seconds),
                              ),
                          ],
                        ),
                      ),
                      const _CardDivider(),
                      SettingsRow(
                        icon: Icons.skip_previous_rounded,
                        title: strings.skipOutroLabel,
                        subtitle: strings.skipOutroHint,
                        below: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final seconds in const [0, 10, 20, 30])
                              ChoiceChipPill(
                                key: ValueKey('outro-skip-$seconds'),
                                label: seconds == 0
                                    ? strings.skipOff
                                    : strings.skipSecondsValue(seconds),
                                selected: playback.outroSkipSeconds == seconds,
                                onTap: () => playbackNotifier
                                    .setOutroSkipSeconds(seconds),
                              ),
                          ],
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

class _CardDivider extends StatelessWidget {
  const _CardDivider();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Divider(color: context.colors.cardBorder),
    );
  }
}
