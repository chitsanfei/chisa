import 'package:material_ui/material_ui.dart';

/// 全 App 统一的动效时长与曲线，并在系统「降低动效」时归零。
abstract final class AppMotion {
  static const Duration fast = Duration(milliseconds: 150);
  static const Duration normal = Duration(milliseconds: 240);
  static const Duration slow = Duration(milliseconds: 420);
  static const Duration emphasized = Duration(milliseconds: 520);

  /// 大多数进入 / 展开动画。
  static const Curve standard = Curves.easeOutCubic;

  /// 强调型过渡（导航指示器、弹层）。
  static const Curve emphasize = Curves.easeOutQuart;

  /// 带一点回弹的切换。
  static const Curve spring = Curves.easeOutBack;

  static bool reduce(BuildContext context) {
    return MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  }

  /// 系统关闭动画时返回 [Duration.zero]，否则返回给定时长。
  static Duration of(BuildContext context, Duration duration) {
    return reduce(context) ? Duration.zero : duration;
  }

  static Duration fastOf(BuildContext context) => of(context, fast);

  static Duration normalOf(BuildContext context) => of(context, normal);

  static Duration slowOf(BuildContext context) => of(context, slow);
}
