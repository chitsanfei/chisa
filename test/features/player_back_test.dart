import 'package:chisa/data/providers/hanime_providers.dart';
import 'package:chisa/domain/entities/film.dart';
import 'package:chisa/domain/entities/film_detail.dart';
import 'package:chisa/domain/repositories/detail_repository.dart';
import 'package:chisa/features/player/presentation/player_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('播放页在首帧前就提供返回按钮', (tester) async {
    final router = GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => Scaffold(
            body: TextButton(
              onPressed: () => context.push('/play'),
              child: const Text('open'),
            ),
          ),
        ),
        GoRoute(
          path: '/play',
          builder: (context, state) => const PlayerPage(videoId: '42'),
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          detailRepositoryProvider.overrideWithValue(
            _EmptyDetailRepository(),
          ),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    // 还在加载（没有控制器）时，返回按钮已经存在。
    expect(find.byIcon(Icons.arrow_back_rounded), findsOneWidget);

    await tester.pumpAndSettle();
    expect(find.text('播放地址已过期'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await tester.pumpAndSettle();
    expect(find.text('open'), findsOneWidget);
  });
}

/// 没有任何直链，让播放页快速进入错误态，避免依赖视频插件。
class _EmptyDetailRepository implements DetailRepository {
  @override
  Future<FilmDetail> fetchDetail(String videoId, {bool refresh = false}) async {
    return FilmDetail(
      film: Film(
        id: videoId,
        title: '测试影片',
        tags: const [],
        durationMinutes: 10,
        artworkSeed: 1,
      ),
    );
  }
}
