import 'package:cached_network_image/cached_network_image.dart';
import 'package:chisa/app/chisa_app.dart';
import 'package:chisa/app/router.dart';
import 'package:chisa/core/utils/cover_preloader.dart';
import 'package:chisa/data/providers/favorite_providers.dart';
import 'package:chisa/data/providers/home_providers.dart';
import 'package:chisa/data/providers/hanime_providers.dart';
import 'package:chisa/data/providers/storage_providers.dart';
import 'package:chisa/data/repositories/local_favorite_repository.dart';
import 'package:chisa/data/repositories/mock_home_repository.dart';
import 'package:chisa/domain/entities/film.dart';
import 'package:chisa/domain/entities/home_feed.dart';
import 'package:chisa/domain/entities/search.dart';
import 'package:chisa/domain/repositories/home_repository.dart';
import 'package:chisa/domain/repositories/search_repository.dart';
import 'package:chisa/features/age_gate/age_gate_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/memory_key_value_store.dart';

void main() {
  testWidgets('首页按宽度桶预热头图与泳道封面', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    appRouter.go('/');

    final captured = <ImageProvider>[];
    final preloader = CoverPreloader(
      precache: (provider, context) {
        captured.add(provider);
        return Future<void>.value();
      },
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          keyValueStoreProvider.overrideWithValue(
            MemoryKeyValueStore({ageGateStorageKey: 'true'}),
          ),
          homeRepositoryProvider.overrideWithValue(const _FakeHomeRepository()),
          favoriteRepositoryProvider.overrideWithValue(
            LocalFavoriteRepository(store: MemoryKeyValueStore()),
          ),
          coverPreloaderProvider.overrideWithValue(preloader),
        ],
        child: const ChisaApp(),
      ),
    );
    await tester.pumpAndSettle();

    final widths = captured
        .whereType<ResizeImage>()
        .map((image) => image.width)
        .toSet();
    // 头图 358 逻辑宽 × 3 → 1280；海报 132 × 3 → 480。
    // 本地历史为空时，站点自带的「继续观看」泳道不会出现在合并后的 feed 里。
    expect(widths, containsAll(<int>[1280, 480]));
    expect(captured, hasLength(5));

    final first = captured.first as ResizeImage;
    expect(first.width, 1280);
    final provider = first.imageProvider as CachedNetworkImageProvider;
    expect(provider.cacheKey, 'https://img.test/featured.jpg');
    expect(provider.maxWidth, 1280);
    expect(provider.maxHeight, (1280 * 4 / 3).round());
  });

  testWidgets('发现页新结果按网格宽度桶预热前 6 张封面', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    appRouter.go('/');

    final captured = <ImageProvider>[];
    final preloader = CoverPreloader(
      precache: (provider, context) {
        captured.add(provider);
        return Future<void>.value();
      },
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          keyValueStoreProvider.overrideWithValue(
            MemoryKeyValueStore({ageGateStorageKey: 'true'}),
          ),
          searchRepositoryProvider.overrideWithValue(
            const _FakeSearchRepository(),
          ),
          homeRepositoryProvider.overrideWithValue(const MockHomeRepository()),
          favoriteRepositoryProvider.overrideWithValue(
            LocalFavoriteRepository(store: MemoryKeyValueStore()),
          ),
          coverPreloaderProvider.overrideWithValue(preloader),
        ],
        child: const ChisaApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('發現'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    if (find.text('看看最新上架').evaluate().isNotEmpty) {
      await tester.tap(find.text('看看最新上架'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));
    }

    // 网格卡片逻辑宽 (390 - 32 - 14) / 2 = 172；× DPR 3 = 516 → 640 桶。
    expect(captured, hasLength(6));
    for (final image in captured.cast<ResizeImage>()) {
      expect(image.width, 640);
    }
  });
}

class _FakeHomeRepository implements HomeRepository {
  const _FakeHomeRepository();

  @override
  Future<HomeFeed> fetchHome() async {
    Film film(String id, String name) => Film(
      id: id,
      title: name,
      tags: const [],
      durationMinutes: 10,
      artworkSeed: 1,
      coverUrl: 'https://img.test/$id.jpg?secure=token',
    );
    return HomeFeed(
      featured: const Film(
        id: 'featured',
        title: '头图',
        tags: [],
        durationMinutes: 10,
        artworkSeed: 1,
        coverUrl: 'https://img.test/featured.jpg?secure=token',
      ),
      sections: [
        HomeSection(
          title: '继续观看',
          kind: HomeSectionKind.continueWatching,
          films: [film('c1', 'C1'), film('c2', 'C2')],
        ),
        HomeSection(
          title: '本周热门',
          kind: HomeSectionKind.poster,
          films: [
            film('p1', 'P1'),
            film('p2', 'P2'),
            film('p3', 'P3'),
            film('p4', 'P4'),
            film('p5', 'P5'),
          ],
        ),
      ],
    );
  }
}

class _FakeSearchRepository implements SearchRepository {
  const _FakeSearchRepository();

  @override
  Future<SearchResult> search(SearchQuery query) async {
    return SearchResult(
      films: [
        for (var i = 0; i < 8; i++)
          Film(
            id: '$i',
            title: '影片 $i',
            tags: const [],
            durationMinutes: 10,
            artworkSeed: 1,
            coverUrl: 'https://img.test/$i.jpg',
          ),
      ],
      query: query,
      hasMore: false,
    );
  }
}
