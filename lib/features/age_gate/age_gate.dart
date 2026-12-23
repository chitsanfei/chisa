import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/glass/glass_surface.dart';
import '../../core/glass/glass_tokens.dart';
import '../../core/theme/app_colors.dart';
import '../../shared/widgets/pressable.dart';
import 'age_gate_controller.dart';

/// 首次启动的 18+ 门槛：确认后写入本机，之后不再拦截。
class AgeGate extends ConsumerWidget {
  const AgeGate({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final confirmed = ref.watch(ageGateProvider);
    if (confirmed == null) {
      // 读取本地标记通常只花几毫秒，先用纯色底避免内容闪一下。
      return ColoredBox(color: context.colors.background);
    }
    if (confirmed) return child;

    return _AgeGateScreen(
      onConfirm: () => ref.read(ageGateProvider.notifier).confirm(),
    );
  }
}

class _AgeGateScreen extends StatefulWidget {
  const _AgeGateScreen({required this.onConfirm});

  final Future<void> Function() onConfirm;

  @override
  State<_AgeGateScreen> createState() => _AgeGateScreenState();
}

class _AgeGateScreenState extends State<_AgeGateScreen> {
  bool _declined = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Material(
      color: colors.background,
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 32),
            child: GlassSurface(
              material: GlassMaterial.regular,
              backdrop: false,
              radius: 28,
              padding: const EdgeInsets.fromLTRB(24, 28, 24, 22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: colors.accent.withValues(alpha: 0.14),
                        border: Border.all(
                          color: colors.accent.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Center(
                        child: Text(
                          '18+',
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                            color: colors.accent,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    '成人内容提示',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                      color: colors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '本应用仅面向年满 18 岁的成年人。内容可能包含成人题材，'
                    '请确认你已达到所在地区的法定成年年龄。',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.65,
                      color: colors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '隐私：无需登录，不收集账号信息；收藏与观看记录只保存在本机。'
                    '网络请求只用于读取公开页面，不向第三方出售数据。',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11,
                      height: 1.6,
                      color: colors.textTertiary,
                    ),
                  ),
                  const SizedBox(height: 22),
                  if (_declined)
                    Text(
                      '请关闭应用。',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: colors.textSecondary,
                      ),
                    )
                  else ...[
                    Pressable(
                      onTap: () => widget.onConfirm(),
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 46),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        decoration: BoxDecoration(
                          color: colors.accent,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Center(
                          child: Text(
                            '我已满 18 岁，进入',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: colors.onAccent,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: () => setState(() => _declined = true),
                      child: const Text('未满 18 岁'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
