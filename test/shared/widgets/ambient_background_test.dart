// Synthetic regression test for the shared ambient background.
//
// Only fixed synthetic theme tokens are used: no providers, real content,
// assets, network or device. AmbientBackground is rendered at a representative
// phone size and sampled along horizontal rows. The old centered RadialGradient
// vignette plus corner glows made each row bright in the middle and dark at the
// edges; the theme base gradient is vertical only, so every horizontal row must
// stay flat while the top-to-bottom gradient remains visible.

import 'dart:ui' as ui;

import 'package:chisa/core/theme/app_colors.dart';
import 'package:chisa/shared/widgets/ambient_background.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const Size _phone = Size(411, 891);
const double _devicePixelRatio = 3;

/// Neutral fixed surface: distinct top/bottom grays, no glow, dark vignette.
///
/// The vignette is opaque black so the legacy centered gradient produces a
/// measurable center-to-edge spread at the top and bottom rows.
final AppColors _neutral = AppColors.dark.copyWith(
  background: const Color(0xFF4C4C4C),
  backgroundTop: const Color(0xFFB4B4B4),
  ambientGlowA: const Color(0x00000000),
  ambientGlowB: const Color(0x00000000),
  ambientGlowC: const Color(0x00000000),
  ambientVignette: const Color(0xCC000000),
);

const List<double> _rowFractions = [0.1, 0.25, 0.5, 0.75, 0.9];
const List<double> _columnFractions = [0.02, 0.1, 0.3, 0.5, 0.7, 0.9, 0.98];
const double _flatTolerance = 3;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('ambient rows are flat while the theme gradient stays vertical', (
    tester,
  ) async {
    tester.view.physicalSize = _phone * _devicePixelRatio;
    tester.view.devicePixelRatio = _devicePixelRatio;
    addTearDown(tester.view.reset);

    final boundaryKey = GlobalKey();
    await tester.pumpWidget(_Harness(boundaryKey: boundaryKey));
    await tester.pumpAndSettle();

    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(boundaryKey),
    );
    final image = await tester.runAsync(() => boundary.toImage());
    expect(image, isNotNull);
    addTearDown(image!.dispose);

    final byteData = await tester.runAsync(
      () => image.toByteData(format: ui.ImageByteFormat.rawRgba),
    );
    expect(byteData, isNotNull);
    final pixels = byteData!.buffer.asUint8List();
    final width = image.width;
    final height = image.height;

    double luminanceAt(int x, int y) {
      final offset = (y * width + x) * 4;
      return 0.2126 * pixels[offset] +
          0.7152 * pixels[offset + 1] +
          0.0722 * pixels[offset + 2];
    }

    final rowLuminance = <double>[];
    final rowSpreads = <double>[];
    for (final rowFraction in _rowFractions) {
      final y = (height * rowFraction).round().clamp(0, height - 1);
      final samples = [
        for (final columnFraction in _columnFractions)
          luminanceAt((width * columnFraction).round().clamp(0, width - 1), y),
      ];
      final spread =
          samples.reduce((a, b) => a > b ? a : b) -
          samples.reduce((a, b) => a < b ? a : b);
      final centerToEdge = samples[samples.length ~/ 2] - samples.last;
      rowLuminance.add(samples[samples.length ~/ 2]);
      rowSpreads.add(spread);
      // ignore: avoid_print
      print(
        'ambient row=${rowFraction.toStringAsFixed(2)} '
        'spread=${spread.toStringAsFixed(2)} '
        'centerToEdge=${centerToEdge.toStringAsFixed(2)} '
        'samples=${samples.map((v) => v.toStringAsFixed(1)).join(',')}',
      );
    }

    for (var i = 0; i < _rowFractions.length; i++) {
      expect(
        rowSpreads[i],
        lessThanOrEqualTo(_flatTolerance),
        reason:
            'Horizontal row at ${_rowFractions[i] * 100}% is not flat '
            '(spread ${rowSpreads[i]}).',
      );
    }

    // A flat fill would also pass the spread check; keep the theme's existing
    // top-to-bottom base gradient visible.
    expect(
      rowLuminance.first - rowLuminance.last,
      greaterThan(20),
      reason: 'Theme base gradient is missing or inverted.',
    );
  });
}

class _Harness extends StatelessWidget {
  const _Harness({required this.boundaryKey});

  final GlobalKey boundaryKey;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Theme(
        data: ThemeData(extensions: [_neutral]),
        child: RepaintBoundary(
          key: boundaryKey,
          child: const SizedBox.expand(child: AmbientBackground()),
        ),
      ),
    );
  }
}
