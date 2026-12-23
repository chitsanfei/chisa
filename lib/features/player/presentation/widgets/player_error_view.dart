import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../shared/hanime_error_copy.dart';
import '../../../../shared/widgets/hanime_error_action_button.dart';

class PlayerErrorView extends StatelessWidget {
  const PlayerErrorView({
    super.key,
    required this.copy,
    required this.onRetry,
    this.onVerify,
    this.onViewCached,
    this.onReport,
  });

  final HanimeErrorCopy copy;
  final VoidCallback onRetry;
  final VoidCallback? onVerify;
  final VoidCallback? onViewCached;
  final VoidCallback? onReport;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.play_disabled_rounded,
              size: 36,
              color: Colors.white38,
            ),
            const SizedBox(height: 14),
            Text(
              copy.message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                height: 1.5,
                fontWeight: FontWeight.w600,
                color: Colors.white70,
              ),
            ),
            if (copy.hint != null) ...[
              const SizedBox(height: 5),
              Text(
                copy.hint!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 11,
                  height: 1.45,
                  color: Colors.white38,
                ),
              ),
            ],
            const SizedBox(height: 12),
            FilledButton(
              onPressed: onRetry,
              style: FilledButton.styleFrom(
                backgroundColor: context.colors.accent,
                foregroundColor: context.colors.onAccent,
                shape: const StadiumBorder(),
              ),
              child: const Text('重新获取播放地址'),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                HanimeErrorActionButton(
                  copy: copy,
                  onVerify: onVerify,
                  onViewCached: onViewCached,
                  onReport: onReport,
                ),
                TextButton(
                  onPressed: () => context.pop(),
                  child: const Text('返回详情'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
