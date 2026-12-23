import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

/// 预加载并持有玻璃 fragment shader 的程序。
///
/// 只有 Impeller 后端支持 `ImageFilter.shader`（Android / iOS / 部分桌面），
/// web 等后端会退回普通高斯模糊，由 [supportsShaderFilter] 判断。
abstract final class GlassProgram {
  static ui.FragmentProgram? _program;
  static bool _attempted = false;

  static Future<void> preload() async {
    if (_attempted) return;
    _attempted = true;
    try {
      _program = await ui.FragmentProgram.fromAsset('shaders/glass.frag');
    } catch (error) {
      debugPrint(
        'chisa: glass shader unavailable, falling back to blur ($error)',
      );
    }
  }

  static bool get isReady => _program != null;

  static bool get supportsShaderFilter =>
      ui.ImageFilter.isShaderFilterSupported && _program != null;

  static ui.FragmentShader? createShader() => _program?.fragmentShader();
}
