import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../shared/hanime_error_copy.dart';
import '../../../../shared/widgets/hanime_error_action_button.dart';
import '../../../../shared/widgets/skeleton.dart';

class DetailLoading extends StatelessWidget {
  const DetailLoading({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: EdgeInsets.zero,
      physics: const NeverScrollableScrollPhysics(),
      children: [
        const SkeletonBox(height: 340, radius: 0, opacity: 0.06),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 20, 18, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SkeletonBox(height: 24, radius: 8),
              const SizedBox(height: 10),
              const FractionallySizedBox(
                widthFactor: 0.65,
                child: SkeletonBox(height: 24, radius: 8),
              ),
              const SizedBox(height: 16),
              const SkeletonBox(width: 220, height: 12, radius: 6),
              const SizedBox(height: 20),
              Row(
                children: [
                  const SkeletonBox(width: 34, height: 34, radius: 17),
                  const SizedBox(width: 9),
                  const SkeletonBox(width: 92, height: 11, radius: 5),
                ],
              ),
              const SizedBox(height: 22),
              Row(
                children: [
                  const Expanded(child: SkeletonBox(height: 50, radius: 25)),
                  const SizedBox(width: 10),
                  const SkeletonBox(width: 50, height: 50, radius: 25),
                ],
              ),
              const SizedBox(height: 26),
              for (var i = 0; i < 3; i++) ...[
                SkeletonBox(
                  height: 11,
                  radius: 5,
                  opacity: i == 2 ? 0.035 : 0.045,
                ),
                const SizedBox(height: 9),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class DetailError extends StatelessWidget {
  const DetailError({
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
    final colors = context.colors;

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_rounded, size: 34, color: colors.textTertiary),
            const SizedBox(height: 14),
            Text(
              copy.message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                height: 1.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (copy.hint != null) ...[
              const SizedBox(height: 4),
              Text(
                copy.hint!,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 10.5, color: colors.textTertiary),
              ),
            ],
            const SizedBox(height: 10),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextButton(onPressed: onRetry, child: const Text('重试')),
                HanimeErrorActionButton(
                  copy: copy,
                  onVerify: onVerify,
                  onViewCached: onViewCached,
                  onReport: onReport,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
