import 'package:material_ui/material_ui.dart';

import '../../../../core/glass/glass_tokens.dart';
import '../../../../core/i18n/app_strings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/icon_plate.dart';
import '../../../../shared/widgets/pressable.dart';

/// 分组小标题（外觀 / 播放 / 語言 …）。
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key});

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

/// 设置项统一行：图标 + 标题/说明 + 右侧控件，可附带下方选项区。
class SettingsRow extends StatelessWidget {
  const SettingsRow({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.trailing,
    this.below,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Widget? trailing;
  final Widget? below;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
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
                    style: TextStyle(
                      fontSize: 10.5,
                      color: colors.textTertiary,
                    ),
                  ),
                ],
              ),
            ),
            if (trailing != null) ...[const SizedBox(width: 8), trailing!],
          ],
        ),
        if (below != null) ...[const SizedBox(height: 12), below!],
      ],
    );
  }
}

class ChoiceChipPill extends StatelessWidget {
  const ChoiceChipPill({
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

class ThemeModeSwitch extends StatelessWidget {
  const ThemeModeSwitch({
    super.key,
    required this.value,
    required this.onChanged,
  });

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
            OptionPill(
              label: option.label,
              selected: value == option.mode,
              onTap: () => onChanged(option.mode),
            ),
        ],
      ),
    );
  }
}

class PresetSwitch extends StatelessWidget {
  const PresetSwitch({super.key, required this.value, required this.onChanged});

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
          OptionPill(
            label: strings.presetRestrained,
            selected: value == GlassPreset.restrained,
            onTap: () => onChanged(GlassPreset.restrained),
          ),
          OptionPill(
            label: strings.presetJelly,
            selected: value == GlassPreset.jelly,
            onTap: () => onChanged(GlassPreset.jelly),
          ),
        ],
      ),
    );
  }
}

class OptionPill extends StatelessWidget {
  const OptionPill({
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

class StorageRow extends StatelessWidget {
  const StorageRow({
    super.key,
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

class InfoRow extends StatelessWidget {
  const InfoRow({super.key, required this.label, required this.value});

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

String formatBytes(int bytes) {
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

String themeModeLabel(AppStrings strings, ThemeMode mode) {
  return switch (mode) {
    ThemeMode.dark => strings.themeDark,
    ThemeMode.light => strings.themeLight,
    ThemeMode.system => strings.themeSystem,
  };
}

String formatSpeed(double speed) {
  return speed == speed.roundToDouble()
      ? speed.toStringAsFixed(0)
      : speed.toStringAsFixed(2).replaceFirst(RegExp(r'0$'), '');
}
