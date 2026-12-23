import 'dart:async';

import 'package:chisa/app/chisa_app.dart';
import 'package:chisa/app/router.dart';
import 'package:chisa/core/deeplinks/app_link_source.dart';
import 'package:chisa/core/share/share_service.dart';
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
  testWidgets('初始深链直达详情页，分享按钮调用分享服务', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    appRouter.go('/');

    final links = _FakeAppLinkSource(initial: Uri.parse('chisa://watch/A80'));
    addTearDown(links.dispose);
    final share = _FakeShareService();

    await tester.pumpWidget(_app(links: links, share: share));
    await tester.pumpAndSettle();

    expect(find.text('详情标题 A80'), findsOneWidget);
    expect(find.text('简介文本'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.share_rounded));
    await tester.pump();
    expect(share.shared.single.id, 'A80');
  });

  testWidgets('运行中收到深链跳到对应详情', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    appRouter.go('/');

    final links = _FakeAppLinkSource();
    addTearDown(links.dispose);

    await tester.pumpWidget(_app(links: links, share: _FakeShareService()));
    await tester.pumpAndSettle();

    links.emit(Uri.parse('chisa://watch/A81'));
    await tester.pumpAndSettle();

    expect(find.text('详情标题 A81'), findsOneWidget);
  });
}

Widget _app({required AppLinkSource links, required ShareService share}) {
  return ProviderScope(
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
      appLinkSourceProvider.overrideWithValue(links),
      shareServiceProvider.overrideWithValue(share),
    ],
    child: const ChisaApp(),
  );
}

class _FakeAppLinkSource implements AppLinkSource {
  _FakeAppLinkSource({this.initial});

  final Uri? initial;
  final StreamController<Uri> _controller = StreamController<Uri>.broadcast();

  void emit(Uri uri) => _controller.add(uri);

  Future<void> dispose() => _controller.close();

  @override
  Future<Uri?> getInitialLink() async => initial;

  @override
  Stream<Uri> get linkStream => _controller.stream;
}

class _FakeShareService implements ShareService {
  final List<Film> shared = [];

  @override
  Future<void> shareFilm(Film film) async {
    shared.add(film);
  }
}

class _FakeSearchRepository implements SearchRepository {
  @override
  Future<SearchResult> search(SearchQuery query) async {
    return SearchResult(films: const [], query: query, hasMore: false);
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
