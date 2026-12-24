import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

/// iOS / macOS 使用 Cupertino 转场，并由 [ChisaRouteEdgeBackDetector] 驱动
/// 路由自身的交互式返回：拖动时进度跟手，松手不满阈值/反向时回弹取消。
const PageTransitionsBuilder chisaCupertinoPageTransitionsBuilder =
    _ChisaCupertinoPageTransitionsBuilder();

/// Android：普通返回转场交给 Flutter 官方的 [PredictiveBackPageTransitionsBuilder]
/// （系统边缘手势 / Android 14+ 预测返回 / 三键返回按钮）；三键模式没有系统
/// 边缘手势，由同一检测器在左边缘窄条补“左边缘右滑返回”。系统预测返回开始时
/// `route.popGestureInProgress` 为 true，检测器不介入，避免一次返回触发两次 pop。
class ChisaAndroidPageTransitionsBuilder extends PageTransitionsBuilder {
  const ChisaAndroidPageTransitionsBuilder();

  static const _predictive = PredictiveBackPageTransitionsBuilder();

  @override
  Duration get transitionDuration => _predictive.transitionDuration;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final transition = _predictive.buildTransitions<T>(
      route,
      context,
      animation,
      secondaryAnimation,
      child,
    );
    if (route.isFirst) return transition;
    return ChisaRouteEdgeBackDetector(
      route: route,
      interactive: false,
      child: transition,
    );
  }
}

class _ChisaCupertinoPageTransitionsBuilder extends PageTransitionsBuilder {
  const _ChisaCupertinoPageTransitionsBuilder();

  @override
  Duration get transitionDuration =>
      const CupertinoPageTransitionsBuilder().transitionDuration;

  @override
  DelegatedTransitionBuilder? get delegatedTransition =>
      const CupertinoPageTransitionsBuilder().delegatedTransition;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final content = route.isFirst
        ? child
        : ChisaRouteEdgeBackDetector(
            route: route,
            interactive: true,
            child: child,
          );
    return CupertinoPageTransition(
      primaryRouteAnimation: animation,
      secondaryRouteAnimation: secondaryAnimation,
      linearTransition: route.popGestureInProgress,
      child: content,
    );
  }
}

enum _EdgeBackMode { none, interactivePop, simplePop, vetoedPop }

/// 路由级左边缘右滑返回检测器。
///
/// - 只在左边缘窄条（20dp + 左侧安全区）挂指针监听，中部的横向拖动继续由
///   列表/播放器进度手势处理；
/// - [interactive] 为 true（iOS）时调用路由公开的 predictive-back 手势 API
///   驱动真实转场进度，支持半途松手回弹与反向取消；
/// - [interactive] 为 false（Android 三键模式）时在达到距离/速度阈值后触发
///   `Navigator.maybePop()`，只返回一层；
/// - PopScope 否决返回（`popDisposition == doNotPop`，如播放器全屏）时，
///   不直接 pop，而是调用 `maybePop()` 让页面优先处理（退出全屏等）。
class ChisaRouteEdgeBackDetector extends StatefulWidget {
  const ChisaRouteEdgeBackDetector({
    super.key,
    required this.route,
    required this.child,
    this.interactive = false,
    this.edgeWidth = 20,
    this.minDistance = 64,
    this.minVelocity = 350,
  });

  final PageRoute<dynamic> route;
  final Widget child;
  final bool interactive;
  final double edgeWidth;
  final double minDistance;
  final double minVelocity;

  @override
  State<ChisaRouteEdgeBackDetector> createState() =>
      _ChisaRouteEdgeBackDetectorState();
}

class _ChisaRouteEdgeBackDetectorState
    extends State<ChisaRouteEdgeBackDetector> {
  late final HorizontalDragGestureRecognizer _recognizer;
  _EdgeBackMode _mode = _EdgeBackMode.none;
  double _distance = 0;
  double _progress = 1;

  @override
  void initState() {
    super.initState();
    _recognizer = HorizontalDragGestureRecognizer(debugOwner: this)
      ..onStart = _handleStart
      ..onUpdate = _handleUpdate
      ..onEnd = _handleEnd
      ..onCancel = _handleCancel;
  }

  @override
  void dispose() {
    if (_mode == _EdgeBackMode.interactivePop && widget.route.isCurrent) {
      widget.route.handleCancelBackGesture();
    }
    _recognizer.dispose();
    super.dispose();
  }

  bool get _routeSettled =>
      widget.route.isCurrent &&
      widget.route.animation?.isCompleted == true &&
      !widget.route.popGestureInProgress;

  bool get _canPopGesture => _routeSettled && widget.route.popGestureEnabled;

  bool get _canVetoedGesture =>
      _routeSettled &&
      widget.route.popDisposition == RoutePopDisposition.doNotPop;

  void _addPointer(PointerDownEvent event) {
    if (_canPopGesture || _canVetoedGesture) {
      _recognizer.addPointer(event);
    }
  }

  void _handleStart(DragStartDetails details) {
    if (_canPopGesture) {
      if (widget.interactive) {
        _mode = _EdgeBackMode.interactivePop;
        _progress = 1;
        widget.route.handleStartBackGesture(progress: _progress);
      } else {
        _mode = _EdgeBackMode.simplePop;
        _distance = 0;
      }
      return;
    }
    if (_canVetoedGesture) {
      _mode = _EdgeBackMode.vetoedPop;
      _distance = 0;
      return;
    }
    _mode = _EdgeBackMode.none;
  }

  void _handleUpdate(DragUpdateDetails details) {
    final delta = details.primaryDelta ?? 0;
    switch (_mode) {
      case _EdgeBackMode.interactivePop:
        final width = context.size?.width ?? 1;
        _progress = (_progress - delta / (width <= 0 ? 1 : width)).clamp(
          0.0,
          1.0,
        );
        widget.route.handleUpdateBackGestureProgress(progress: _progress);
      case _EdgeBackMode.simplePop:
      case _EdgeBackMode.vetoedPop:
        // 只累计“从左向右”；反向拖动退回 0。
        _distance = math.max(0, _distance + delta);
      case _EdgeBackMode.none:
        break;
    }
  }

  void _handleEnd(DragEndDetails details) {
    final mode = _mode;
    _mode = _EdgeBackMode.none;
    final distance = _distance;
    _distance = 0;
    final velocity = details.velocity.pixelsPerSecond.dx;
    switch (mode) {
      case _EdgeBackMode.interactivePop:
        if (!widget.route.isCurrent) return;
        final width = context.size?.width ?? 1;
        final velocityFraction = velocity / (width <= 0 ? 1 : width);
        final progress = _progress;
        if (widget.route.popDisposition == RoutePopDisposition.doNotPop) {
          // 拖动期间出现 PopScope 否决：回弹并交给页面处理。
          widget.route.handleCancelBackGesture();
          if (progress <= 0.5 || velocityFraction >= 1) {
            widget.route.navigator?.maybePop();
          }
          return;
        }
        final commit =
            velocityFraction >= 1.0 ||
            (velocityFraction > -1.0 && progress < 0.5);
        if (commit) {
          widget.route.handleCommitBackGesture();
        } else {
          widget.route.handleCancelBackGesture();
        }
      case _EdgeBackMode.simplePop:
      case _EdgeBackMode.vetoedPop:
        if (!widget.route.isCurrent) return;
        if (distance >= widget.minDistance ||
            velocity >= widget.minVelocity) {
          widget.route.navigator?.maybePop();
        }
      case _EdgeBackMode.none:
        break;
    }
  }

  void _handleCancel() {
    final mode = _mode;
    _mode = _EdgeBackMode.none;
    _distance = 0;
    if (mode == _EdgeBackMode.interactivePop && widget.route.isCurrent) {
      widget.route.handleCancelBackGesture();
    }
  }

  @override
  Widget build(BuildContext context) {
    final leftPadding = MediaQuery.paddingOf(context).left;
    final width = math.max(leftPadding, widget.edgeWidth);
    return Stack(
      fit: StackFit.passthrough,
      children: [
        widget.child,
        PositionedDirectional(
          start: 0,
          top: 0,
          bottom: 0,
          width: width,
          child: Listener(
            behavior: HitTestBehavior.translucent,
            onPointerDown: _addPointer,
          ),
        ),
      ],
    );
  }
}
