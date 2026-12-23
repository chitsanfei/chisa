import 'package:chisa/app/chisa_app.dart';
import 'package:chisa/data/providers/favorite_providers.dart';
import 'package:chisa/data/providers/hanime_providers.dart';
import 'package:chisa/data/providers/home_providers.dart';
import 'package:chisa/data/providers/storage_providers.dart';
import 'package:chisa/data/repositories/local_favorite_repository.dart';
import 'package:chisa/data/repositories/mock_home_repository.dart';
import 'package:chisa/domain/entities/comment.dart';
import 'package:chisa/domain/entities/film.dart';
import 'package:chisa/domain/entities/film_detail.dart';
import 'package:chisa/domain/entities/search.dart';
import 'package:chisa/domain/repositories/comment_repository.dart';
import 'package:chisa/domain/repositories/detail_repository.dart';
import 'package:chisa/domain/repositories/search_repository.dart';
import 'package:chisa/features/age_gate/age_gate_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/memory_key_value_store.dart';

void main() {
  testWidgets('发现页搜索 → 详情页', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          keyValueStoreProvider.overrideWithValue(
            MemoryKeyValueStore({ageGateStorageKey: 'true'}),
          ),
          homeRepositoryProvider.overrideWithValue(const MockHomeRepository()),
          searchRepositoryProvider.overrideWithValue(_FakeSearchRepository()),
          detailRepositoryProvider.overrideWithValue(_FakeDetailRepository()),
          commentRepositoryProvider.overrideWithValue(_FakeCommentRepository()),
          favoriteRepositoryProvider.overrideWithValue(
            LocalFavoriteRepository(store: MemoryKeyValueStore()),
          ),
        ],
        child: const ChisaApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.explore_outlined));
    await tester.pumpAndSettle();

    expect(find.text('從一個關鍵詞或分類開始'), findsOneWidget);

    await tester.tap(find.text('看看最新上架'));
    await tester.pumpAndSettle();

    expect(find.text('影片 1'), findsOneWidget);
    expect(find.text('2 部'), findsOneWidget);

    await tester.ensureVisible(find.text('影片 1'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('影片 1'));
    await tester.pumpAndSettle();

    expect(find.text('详情标题 1'), findsOneWidget);
    expect(find.text('简介文本'), findsOneWidget);

    await tester.drag(find.byType(ListView).first, const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(find.text('还没有评论'), findsOneWidget);
  });
}

class _FakeSearchRepository implements SearchRepository {
  @override
  Future<SearchResult> search(SearchQuery query) async {
    final films = [_film('1'), _film('2')];
    return SearchResult(films: films, query: query, hasMore: false);
  }

  Film _film(String id) {
    return Film(
      id: id,
      title: '影片 $id',
      tags: const [],
      durationMinutes: 10,
      artworkSeed: 1,
    );
  }
}

class _FakeDetailRepository implements DetailRepository {
  @override
  Future<FilmDetail> fetchDetail(String videoId, {bool refresh = false}) async {
    return FilmDetail(
      film: Film(
        id: videoId,
        title: '详情标题 $videoId',
        tags: const [],
        durationMinutes: 10,
        artworkSeed: 1,
      ),
      description: '简介文本',
    );
  }
}

class _FakeCommentRepository implements CommentRepository {
  @override
  Future<CommentPage> fetchComments(String videoId, {int offset = 0}) async {
    return CommentPage.empty;
  }
}
