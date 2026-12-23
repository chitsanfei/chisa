import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// 分享观影卡片图片，便于测试注入。
abstract interface class WatchCardShareService {
  Future<void> shareCard({required Uint8List pngBytes, required String text});
}

class PlatformWatchCardShareService implements WatchCardShareService {
  @override
  Future<void> shareCard({
    required Uint8List pngBytes,
    required String text,
  }) async {
    try {
      final directory = await getTemporaryDirectory();
      final file = File(
        '${directory.path}${Platform.pathSeparator}chisa_watch_card.png',
      );
      await file.writeAsBytes(pngBytes, flush: true);
      await SharePlus.instance.share(
        ShareParams(
          text: text,
          subject: 'chisa',
          files: [XFile(file.path, mimeType: 'image/png')],
        ),
      );
    } catch (_) {
      // 平台不支持、写临时文件失败或用户取消时静默处理。
    }
  }
}

final watchCardShareServiceProvider = Provider<WatchCardShareService>(
  (ref) => PlatformWatchCardShareService(),
);
