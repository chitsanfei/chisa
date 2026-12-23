import 'package:material_ui/material_ui.dart';

import '../../core/motion/app_motion.dart';
import '../../core/theme/app_colors.dart';

/// 加载骨架。用低对比度脉冲代替转圈，减少页面跳变；
/// 系统关闭动效时退化为静态色块。
class SkeletonBox extends StatefulWidget {
  const SkeletonBox({
    super.key,
    this.width,
    this.height,
    this.radius = 12,
    this.opacity = 0.055,
  });

  final double? width;
  final double? height;
  final double radius;
  final double opacity;

  @override
  State<SkeletonBox> createState() => _SkeletonBoxState();
}

class _SkeletonBoxState extends State<SkeletonBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );
  late final Animation<double> _pulse = Tween<double>(
    begin: 0.55,
    end: 1,
  ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppMotion.reduce(context)) {
      _controller.stop();
      _controller.value = 1;
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _pulse,
      child: Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          color: context.colors.textPrimary.withValues(alpha: widget.opacity),
          borderRadius: BorderRadius.circular(widget.radius),
        ),
      ),
    );
  }
}

/// 海报卡骨架：3:4 封面 + 两行文字。
class SkeletonPoster extends StatelessWidget {
  const SkeletonPoster({super.key, this.width});

  final double? width;

  @override
  Widget build(BuildContext context) {
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        const AspectRatio(
          aspectRatio: 3 / 4,
          child: SkeletonBox(radius: 18, opacity: 0.06),
        ),
        const SizedBox(height: 9),
        const SkeletonBox(height: 11, radius: 6, opacity: 0.05),
        const SizedBox(height: 6),
        FractionallySizedBox(
          alignment: Alignment.centerLeft,
          widthFactor: 0.6,
          child: const SkeletonBox(height: 8, radius: 4, opacity: 0.04),
        ),
      ],
    );
    return width == null ? body : SizedBox(width: width, child: body);
  }
}
