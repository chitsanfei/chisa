import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';

/// 全局氛围背景：只保留主题的纵向基础渐变。
///
/// 居中径向暗角和大尺寸边缘辉光在整屏上会叠出「中心亮、四周暗」的光晕，
/// 在 Android 真机（尤其是 Impeller）上尤其明显；这里统一收敛为干净的
/// 主题底色渐变，玻璃层继续各自负责折射与模糊。
class AmbientBackground extends StatelessWidget {
  const AmbientBackground({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return IgnorePointer(
      child: RepaintBoundary(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [colors.backgroundTop, colors.background],
            ),
          ),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}
