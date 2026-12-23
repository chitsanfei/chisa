import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 从系统（Android 12+ Material You）读取到的一组壁纸取色。
@immutable
class DynamicPalette {
  const DynamicPalette({
    required this.primary,
    required this.primarySoft,
    required this.warm,
    required this.cool,
  });

  final Color primary;
  final Color primarySoft;
  final Color warm;
  final Color cool;

  static DynamicPalette? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final primary = _color(raw['primary']);
    if (primary == null) return null;
    final soft = _color(raw['primarySoft']) ?? primary;
    final warm = _color(raw['warm']) ?? primary;
    final cool = _color(raw['cool']) ?? primary;
    return DynamicPalette(
      primary: primary,
      primarySoft: soft,
      warm: warm,
      cool: cool,
    );
  }

  static Color? _color(Object? value) {
    if (value is! int) return null;
    return Color(value);
  }
}

/// 动态取色来源；不支持或读取失败时返回 null，由主题回退到默认配色。
abstract interface class DynamicColorSource {
  Future<DynamicPalette?> read();
}

class MethodChannelDynamicColorSource implements DynamicColorSource {
  const MethodChannelDynamicColorSource({
    this.channel = const MethodChannel('me.chitsanfei.chisa/dynamic_colors'),
  });

  final MethodChannel channel;

  @override
  Future<DynamicPalette?> read() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return null;
    }
    try {
      final raw = await channel.invokeMethod<Object?>('readPalette');
      return DynamicPalette.fromMap(raw);
    } catch (_) {
      // Android 11 及以下或通道不可用时静默回退。
      return null;
    }
  }
}

final dynamicColorSourceProvider = Provider<DynamicColorSource>(
  (ref) => const MethodChannelDynamicColorSource(),
);

final dynamicPaletteProvider = FutureProvider<DynamicPalette?>((ref) async {
  try {
    return await ref.watch(dynamicColorSourceProvider).read();
  } catch (_) {
    return null;
  }
});
