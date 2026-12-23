import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/session/session_recovery.dart';
import '../core/theme/app_colors.dart';
import '../data/providers/history_providers.dart';
import 'router.dart';

/// 启动时如果检测到上次异常退出，就在当前界面之上盖一张恢复卡片。
class SessionRecoveryOverlay extends ConsumerWidget {
  const SessionRecoveryOverlay({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final previous = ref.watch(sessionRecoveryProvider).value?.previous;
    if (previous == null) return child;

    return Stack(
      fit: StackFit.expand,
      children: [
        child,
        Positioned.fill(
          child: ColoredBox(
            color: Colors.black.withValues(alpha: 0.66),
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 360),
                  child: _RecoveryCard(
                    onRestart: () => unawaited(_restart(ref)),
                    onContinue: () => unawaited(_continue(ref, previous)),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

Future<void> _restart(WidgetRef ref) async {
  await ref.read(sessionRecoveryProvider.notifier).dismissRecovery();
  _safeGo('/');
}

Future<void> _continue(WidgetRef ref, SessionSnapshot previous) async {
  await ref.read(sessionRecoveryProvider.notifier).dismissRecovery();

  final route = previous.lastRoute;
  if (route != null && route != '/' && route.startsWith('/')) {
    _safeGo(route);
    return;
  }

  // 没有记住页面时，退回到最近一条未看完的历史。
  try {
    final history = await ref.read(historyProvider.future);
    for (final entry in history) {
      if (entry.isFinished || entry.position <= Duration.zero) continue;
      _safeGo('/watch/${entry.id}/play?t=${entry.position.inSeconds}');
      return;
    }
  } catch (_) {
    // 历史读不出来就回首页。
  }
  _safeGo('/');
}

void _safeGo(String route) {
  try {
    appRouter.go(route);
  } catch (_) {
    appRouter.go('/');
  }
}

class _RecoveryCard extends StatelessWidget {
  const _RecoveryCard({required this.onRestart, required this.onContinue});

  final VoidCallback onRestart;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Semantics(
      namesRoute: true,
      label: '上次异常退出',
      child: Material(
        color: colors.surfaceHigh,
        borderRadius: BorderRadius.circular(24),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 24, 22, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.restore_rounded, size: 34, color: colors.accentSoft),
              const SizedBox(height: 14),
              const Text(
                '上次异常退出',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Text(
                '检测到上次没有正常退出。可以继续上次停留的页面，或重新开始。',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  height: 1.55,
                  color: colors.textSecondary,
                ),
              ),
              const SizedBox(height: 20),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton(
                    onPressed: onRestart,
                    child: const Text('重新开始'),
                  ),
                  FilledButton(
                    onPressed: onContinue,
                    child: const Text('继续上次'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
