import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../shared/hanime_error_copy.dart';
import 'player_error_view.dart';

/// 播放画面层：视频 / 加载圈 / 错误态。
///
/// 控件与手势在 [PlayerChrome] 和页面状态里，这里只负责画面本身。
class PlayerSurface extends StatelessWidget {
  const PlayerSurface({
    super.key,
    required this.controller,
    required this.error,
    required this.onRetry,
    this.onVerify,
    this.onViewCached,
    this.onReport,
  });

  final VideoPlayerController? controller;
  final HanimeErrorCopy? error;
  final VoidCallback onRetry;
  final VoidCallback? onVerify;
  final VoidCallback? onViewCached;
  final VoidCallback? onReport;

  @override
  Widget build(BuildContext context) {
    final current = controller;
    final initialized = current != null && current.value.isInitialized;

    if (error != null) {
      return PlayerErrorView(
        copy: error!,
        onRetry: onRetry,
        onVerify: onVerify,
        onViewCached: onViewCached,
        onReport: onReport,
      );
    }
    if (initialized) {
      return Center(
        child: AspectRatio(
          aspectRatio: current.value.aspectRatio,
          child: VideoPlayer(current),
        ),
      );
    }
    return Center(
      child: SizedBox(
        width: 26,
        height: 26,
        child: CircularProgressIndicator(
          strokeWidth: 2,
          color: context.colors.accentSoft,
        ),
      ),
    );
  }
}
