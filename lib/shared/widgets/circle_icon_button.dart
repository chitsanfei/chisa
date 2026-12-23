import 'package:material_ui/material_ui.dart';

import 'pressable.dart';

/// 统一的圆形图标按钮（返回、删除等）。
///
/// 背景 / 描边 / 前景色由调用方传入，既可用于深色播放器叠层，也可用于玻璃卡片。
class CircleIconButton extends StatelessWidget {
  const CircleIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    required this.background,
    required this.border,
    required this.foreground,
    this.size = 38,
    this.iconSize,
    this.semanticLabel,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final Color background;
  final Color border;
  final Color foreground;
  final double size;
  final double? iconSize;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final button = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: background,
        border: Border.all(color: border),
      ),
      child: Icon(icon, size: iconSize ?? size * 0.46, color: foreground),
    );

    final labelled = semanticLabel == null
        ? button
        : Semantics(button: true, label: semanticLabel, child: button);
    return Pressable(onTap: onTap, child: labelled);
  }
}
