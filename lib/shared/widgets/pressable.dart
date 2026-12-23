import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../core/motion/app_motion.dart';

/// 统一的按压缩放 + 轻触觉反馈。
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.scale = 0.97,
    this.semanticLabel,
    this.semanticHint,
    this.excludeChildSemantics = false,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double scale;

  /// 读屏软件读到的动作描述；为空时沿用子节点的文字。
  final String? semanticLabel;
  final String? semanticHint;

  /// 有 label 时是否忽略子节点的文字，避免读屏重复播报标题与标签。
  final bool excludeChildSemantics;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  bool get _enabled => widget.onTap != null || widget.onLongPress != null;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: _enabled,
      enabled: _enabled,
      label: widget.semanticLabel,
      hint: widget.semanticHint,
      excludeSemantics:
          widget.excludeChildSemantics && widget.semanticLabel != null,
      onTap: widget.excludeChildSemantics ? widget.onTap : null,
      onLongPress: widget.excludeChildSemantics ? widget.onLongPress : null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: _enabled ? (_) => _setPressed(true) : null,
        onTapUp: _enabled ? (_) => _setPressed(false) : null,
        onTapCancel: _enabled ? () => _setPressed(false) : null,
        onTap: widget.onTap == null
            ? null
            : () {
                HapticFeedback.lightImpact();
                widget.onTap!();
              },
        onLongPress: widget.onLongPress == null
            ? null
            : () {
                HapticFeedback.mediumImpact();
                widget.onLongPress!();
              },
        child: AnimatedScale(
          scale: _pressed ? widget.scale : 1,
          duration: AppMotion.of(context, AppMotion.fast),
          curve: AppMotion.standard,
          child: widget.child,
        ),
      ),
    );
  }
}
