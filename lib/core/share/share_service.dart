import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../domain/entities/film.dart';
import '../deeplinks/deep_link.dart';

/// 分享影片文案。
String shareTextForFilm(Film film) {
  return '在 chisa 观看《${film.title}》：${shareLinkForFilm(film.id)}';
}

/// 分享能力抽象，便于测试注入。
abstract interface class ShareService {
  Future<void> shareFilm(Film film);
}

class PlatformShareService implements ShareService {
  @override
  Future<void> shareFilm(Film film) async {
    try {
      await SharePlus.instance.share(
        ShareParams(
          text: shareTextForFilm(film),
          title: '分享《${film.title}》',
          subject: film.title,
        ),
      );
    } catch (_) {
      // 平台不支持或用户取消时静默处理，不影响详情页。
    }
  }
}

final shareServiceProvider = Provider<ShareService>((ref) {
  return PlatformShareService();
});
