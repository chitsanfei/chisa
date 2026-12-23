/// 玻璃的三种厚度（对应设计稿的 thin / regular / thick）。
enum GlassMaterial { thin, regular, thick }

/// 两套参数预设：Apple 克制的默认档，以及更夸张的「果冻」。
enum GlassPreset { restrained, jelly }

/// 一档玻璃在某个预设下的完整参数。
///
/// 折射 / 色散 / 边缘宽度的单位都是逻辑像素，
/// 在交给 shader 前会按 devicePixelRatio 换算成物理像素。
class GlassTokens {
  const GlassTokens({
    required this.blurSigma,
    required this.refraction,
    required this.dispersion,
    required this.rimWidth,
    required this.rimIntensity,
    required this.sheen,
    required this.grain,
    required this.saturation,
    required this.tintAlpha,
  });

  final double blurSigma;
  final double refraction;
  final double dispersion;
  final double rimWidth;
  final double rimIntensity;
  final double sheen;
  final double grain;
  final double saturation;
  final double tintAlpha;

  /// Apple 克制：几乎透明，只在边缘与高光处可见。
  static const GlassTokens restrained = GlassTokens(
    blurSigma: 18,
    refraction: 1.6,
    dispersion: 0.16,
    rimWidth: 18,
    rimIntensity: 0.55,
    sheen: 0.35,
    grain: 0.035,
    saturation: 0.9,
    tintAlpha: 0.10,
  );

  /// 果冻：更明显的折射、色散与边缘光。
  static const GlassTokens jelly = GlassTokens(
    blurSigma: 18,
    refraction: 3.2,
    dispersion: 0.55,
    rimWidth: 22,
    rimIntensity: 0.85,
    sheen: 0.55,
    grain: 0.04,
    saturation: 0.85,
    tintAlpha: 0.12,
  );

  static GlassTokens resolve(
    GlassMaterial material,
    GlassPreset preset, {
    double? blurSigma,
    double? refraction,
  }) {
    final base = preset == GlassPreset.jelly ? jelly : restrained;
    final (double blur, double scale, double tintScale) = switch (material) {
      GlassMaterial.thin => (10, 0.6, 0.8),
      GlassMaterial.regular => (18, 1.0, 1.0),
      GlassMaterial.thick => (24, 1.3, 1.25),
    };
    final resolved = base.copyWith(
      blurSigma: blur,
      refraction: base.refraction * scale,
      dispersion: base.dispersion * scale,
      rimWidth: base.rimWidth * (0.85 + 0.15 * scale),
      rimIntensity: (base.rimIntensity * (0.85 + 0.15 * scale)).clamp(0.0, 1.2),
      tintAlpha: (base.tintAlpha * tintScale).clamp(0.0, 1.0),
    );
    if (blurSigma == null && refraction == null) return resolved;
    return resolved.copyWith(blurSigma: blurSigma, refraction: refraction);
  }

  GlassTokens copyWith({
    double? blurSigma,
    double? refraction,
    double? dispersion,
    double? rimWidth,
    double? rimIntensity,
    double? sheen,
    double? grain,
    double? saturation,
    double? tintAlpha,
  }) {
    return GlassTokens(
      blurSigma: blurSigma ?? this.blurSigma,
      refraction: refraction ?? this.refraction,
      dispersion: dispersion ?? this.dispersion,
      rimWidth: rimWidth ?? this.rimWidth,
      rimIntensity: rimIntensity ?? this.rimIntensity,
      sheen: sheen ?? this.sheen,
      grain: grain ?? this.grain,
      saturation: saturation ?? this.saturation,
      tintAlpha: tintAlpha ?? this.tintAlpha,
    );
  }
}
