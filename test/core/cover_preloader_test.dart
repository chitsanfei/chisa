import 'package:cached_network_image/cached_network_image.dart';
import 'package:chisa/core/utils/cover_preloader.dart';
import 'package:chisa/domain/entities/film.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('按宽度桶预加载封面并去重', (tester) async {
    final captured = <ImageProvider>[];
    final preloader = CoverPreloader(
      precache: (provider, context) {
        captured.add(provider);
        return Future<void>.value();
      },
    );
    const films = [
      Film(
        id: '1',
        title: 'A',
        tags: [],
        durationMinutes: 10,
        artworkSeed: 1,
        coverUrl: 'https://img.test/a.jpg?secure=old',
      ),
      Film(id: '2', title: 'B', tags: [], durationMinutes: 10, artworkSeed: 2),
      Film(
        id: '3',
        title: 'C',
        tags: [],
        durationMinutes: 10,
        artworkSeed: 3,
        coverUrl: 'https://img.test/c.jpg?secure=new',
      ),
      Film(
        id: '4',
        title: 'D',
        tags: [],
        durationMinutes: 10,
        artworkSeed: 4,
        coverUrl: 'https://img.test/d.jpg',
      ),
    ];

    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(devicePixelRatio: 3),
          child: Builder(
            builder: (ctx) {
              context = ctx;
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );

    // 132 逻辑宽度 × DPR 3 = 396 → 480 桶；limit=2 只取前两张有封面的图。
    expect(
      preloader.preloadFilms(context, films, logicalWidth: 132, limit: 2),
      2,
    );
    expect(captured, hasLength(2));

    final first = captured[0] as ResizeImage;
    expect(first.width, 480);
    expect(first.height, isNull);
    final provider = first.imageProvider as CachedNetworkImageProvider;
    expect(provider.url, 'https://img.test/a.jpg?secure=old');
    expect(provider.cacheKey, 'https://img.test/a.jpg');
    expect(provider.maxWidth, 480);
    expect(provider.maxHeight, 640);

    final second = captured[1] as ResizeImage;
    expect(second.width, 480);
    final secondProvider = second.imageProvider as CachedNetworkImageProvider;
    expect(secondProvider.url, 'https://img.test/c.jpg?secure=new');
    expect(secondProvider.cacheKey, 'https://img.test/c.jpg');

    // 相同 URL + 桶不会重复预热。
    expect(
      preloader.preloadFilms(context, films, logicalWidth: 132, limit: 4),
      1,
    );
    expect(captured, hasLength(3));

    // 不同宽度桶会单独预热一次。
    expect(
      preloader.preloadFilms(context, films, logicalWidth: 300, limit: 1),
      1,
    );
    expect(captured, hasLength(4));
    expect((captured.last as ResizeImage).width, 960);
  });

  testWidgets('封面预加载失败被吞掉，不影响后续调度', (tester) async {
    final captured = <ImageProvider>[];
    final preloader = CoverPreloader(
      precache: (provider, context) {
        captured.add(provider);
        return Future<void>.error(StateError('decode failed'));
      },
    );
    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(devicePixelRatio: 2),
          child: Builder(
            builder: (ctx) {
              context = ctx;
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );

    expect(
      preloader.preloadUrls(
        context,
        ['https://img.test/a.jpg', null, '', 'https://img.test/b.jpg'],
        logicalWidth: 132,
        limit: 3,
      ),
      2,
    );
    await tester.pump();
    expect(captured, hasLength(2));
    expect((captured.first as ResizeImage).width, 320);
    expect(tester.takeException(), isNull);
  });
}
