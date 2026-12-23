import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/glass/glass_settings.dart';
import '../../../../core/glass/glass_surface.dart';
import '../../../../core/glass/glass_tokens.dart';
import '../../../../core/i18n/app_strings.dart';
import '../../../../core/theme/app_colors.dart';

/// 玻璃参数实验室：blur / refraction 滑杆与实时预览。
///
/// 滑杆直接写入 [glassSettingsProvider]，预览和全站玻璃会同步更新。
class GlassLab extends ConsumerWidget {
  const GlassLab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(glassSettingsProvider);
    final notifier = ref.read(glassSettingsProvider.notifier);
    final colors = context.colors;
    final strings = AppStrings.of(context);
    final tokens = GlassTokens.resolve(
      GlassMaterial.regular,
      settings.preset,
      blurSigma: settings.blurSigma,
      refraction: settings.refraction,
    );
    final blur = tokens.blurSigma;
    final refraction = tokens.refraction;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    strings.glassLabTitle,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    strings.glassLabHint,
                    style: TextStyle(
                      fontSize: 10.5,
                      color: colors.textTertiary,
                    ),
                  ),
                ],
              ),
            ),
            TextButton(
              onPressed: settings.hasCustomTuning ? notifier.resetTuning : null,
              style: TextButton.styleFrom(
                foregroundColor: colors.accentSoft,
                disabledForegroundColor: colors.textTertiary,
                textStyle: const TextStyle(fontSize: 11),
                minimumSize: const Size(0, 32),
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              child: Text(strings.glassResetTuning),
            ),
          ],
        ),
        const SizedBox(height: 12),
        const _GlassPreview(),
        const SizedBox(height: 8),
        _SliderRow(
          label: strings.glassBlurLabel,
          valueText: blur.toStringAsFixed(0),
          value: blur,
          min: GlassSettings.minBlurSigma,
          max: GlassSettings.maxBlurSigma,
          divisions: 48,
          sliderKey: const Key('glass-lab-blur-slider'),
          onChanged: notifier.setBlurSigma,
        ),
        _SliderRow(
          label: strings.glassRefractionLabel,
          valueText: refraction.toStringAsFixed(1),
          value: refraction,
          min: GlassSettings.minRefraction,
          max: GlassSettings.maxRefraction,
          divisions: 60,
          sliderKey: const Key('glass-lab-refraction-slider'),
          onChanged: notifier.setRefraction,
        ),
      ],
    );
  }
}

class _GlassPreview extends StatelessWidget {
  const _GlassPreview();

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);

    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: SizedBox(
        height: 140,
        child: Stack(
          fit: StackFit.expand,
          children: [
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xFF31225F),
                    Color(0xFF1E6A8A),
                    Color(0xFF7A3E86),
                  ],
                ),
              ),
            ),
            const CustomPaint(painter: _GlassLabBackdropPainter()),
            Positioned(
              left: -18,
              top: -24,
              child: Container(
                width: 108,
                height: 108,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: Color(0xFFFF6B9A),
                ),
              ),
            ),
            Positioned(
              right: 18,
              bottom: -34,
              child: Container(
                width: 120,
                height: 120,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: Color(0xFF3EE0C4),
                ),
              ),
            ),
            Center(
              child: GlassSurface(
                material: GlassMaterial.regular,
                radius: 24,
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 12,
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.auto_awesome_rounded,
                      size: 16,
                      color: Colors.white,
                    ),
                    SizedBox(width: 7),
                    Text(
                      'chisa',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              left: 12,
              top: 10,
              child: Text(
                strings.glassPreviewLabel,
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.4,
                  color: Colors.white.withValues(alpha: 0.72),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GlassLabBackdropPainter extends CustomPainter {
  const _GlassLabBackdropPainter();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.10)
      ..strokeWidth = 1.5;
    const gap = 22.0;
    for (var x = -size.height; x < size.width; x += gap) {
      canvas.drawLine(
        Offset(x, size.height),
        Offset(x + size.height, 0),
        paint,
      );
    }
    final frame = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = Colors.white.withValues(alpha: 0.12);
    canvas.drawRect(Offset.zero & size, frame);
  }

  @override
  bool shouldRepaint(_GlassLabBackdropPainter oldDelegate) => false;
}

class _SliderRow extends StatelessWidget {
  const _SliderRow({
    required this.label,
    required this.valueText,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.sliderKey,
    required this.onChanged,
  });

  final String label;
  final String valueText;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final Key sliderKey;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                valueText,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: colors.accentSoft,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: colors.accent,
              inactiveTrackColor: colors.cardBorder,
              thumbColor: colors.accentSoft,
              overlayColor: colors.accent.withValues(alpha: 0.14),
              trackHeight: 3,
            ),
            child: Slider(
              key: sliderKey,
              value: value.clamp(min, max).toDouble(),
              min: min,
              max: max,
              divisions: divisions,
              onChanged: onChanged,
            ),
          ),
        ],
      ),
    );
  }
}
