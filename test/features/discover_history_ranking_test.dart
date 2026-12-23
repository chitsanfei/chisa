import 'dart:convert';

import 'package:chisa/app/app_bootstrap.dart';
import 'package:chisa/core/i18n/app_strings.dart';
import 'package:chisa/core/theme/app_theme.dart';
import 'package:chisa/data/providers/hanime_providers.dart';
import 'package:chisa/data/providers/storage_providers.dart';
import 'package:chisa/domain/entities/film.dart';
import 'package:chisa/domain/entities/search.dart';
import 'package:chisa/domain/repositories/search_repository.dart';
import 'package:chisa/features/discover/application/discover_search_notifier.dart';
import 'package:chisa/features/discover/application/search_history_notifier.dart';
import 'package:chisa/features/discover/presentation/discover_page.dart';
import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/memory_key_value_store.dart';

void main() {
  testWidgets('空关键词显示最近搜索与热门排行，支持单条删除与一键清空', (tester) async {
    final store = MemoryKeyValueStore({
      SearchHistoryNotifier.storageKey: jsonEncode(['科幻', '校園']),
    });
    final repository = _FakeSearchRepository();
    final container = _container(store, repository);
    addTearDown(container.dispose);

    await tester.pumpWidget(_wrap(container));
    await tester.pumpAndSettle();

    expect(find.text('最近搜尋'), findsOneWidget);
    expect(find.byKey(const ValueKey('history-chip-科幻')), findsOneWidget);
    expect(find.byKey(const ValueKey('history-chip-校園')), findsOneWidget);
    expect(find.text('熱門排行'), findsOneWidget);
    expect(find.byKey(const Key('hot-ranking-list')), findsOneWidget);
    expect(find.byKey(const ValueKey('hot-rank-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('hot-rank-5')), findsOneWidget);
    expect(find.byKey(const ValueKey('hot-rank-6')), findsNothing);
    expect(find.text('熱門影片 1'), findsOneWidget);
    expect(find.text('熱門影片 5'), findsOneWidget);
    expect(repository.queries, hasLength(1));
    expect(repository.queries.single.sort, SearchSort.views);

    await tester.tap(find.byKey(const ValueKey('history-remove-科幻')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('history-chip-科幻')), findsNothing);
    expect(find.byKey(const ValueKey('history-chip-校園')), findsOneWidget);
    expect(repository.queries, hasLength(1));
    expect(
      store.values[SearchHistoryNotifier.storageKey],
      isNot(contains('科幻')),
    );
    expect(store.values[SearchHistoryNotifier.storageKey], contains('校園'));

    await tester.tap(find.byKey(const Key('clear-search-history')));
    await tester.pumpAndSettle();

    expect(find.text('最近搜尋'), findsNothing);
    expect(find.byKey(const ValueKey('history-chip-校園')), findsNothing);
    expect(find.text('熱門排行'), findsOneWidget);
    expect(container.read(searchHistoryProvider), isEmpty);
  });

  testWidgets('点击最近搜索会记录历史并搜索，热门排行随关键词隐藏', (tester) async {
    final store = MemoryKeyValueStore({
      SearchHistoryNotifier.storageKey: jsonEncode(['科幻', '校園']),
    });
    final repository = _FakeSearchRepository();
    final container = _container(store, repository);
    addTearDown(container.dispose);

    await tester.pumpWidget(_wrap(container));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('history-select-校園')));
    await tester.pumpAndSettle();

    expect(container.read(discoverSearchProvider).query.keyword, '校園');
    expect(repository.queries.last.keyword, '校園');
    expect(repository.queries.last.sort, isNull);
    expect(find.text('搜尋結果影片'), findsOneWidget);
    expect(find.text('最近搜尋'), findsNothing);
    expect(find.text('熱門排行'), findsNothing);
    expect(container.read(searchHistoryProvider), ['校園', '科幻']);
  });

  testWidgets('发现页在 2.0x 字号下显示历史与热门排行不溢出', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    final store = MemoryKeyValueStore({
      SearchHistoryNotifier.storageKey: jsonEncode([
        '科幻',
        '校園',
        '一個相當長的搜尋關鍵詞用來檢查換行與截斷',
      ]),
    });
    final repository = _FakeSearchRepository();
    final container = _container(store, repository);
    addTearDown(container.dispose);

    await tester.pumpWidget(_wrap(container));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('熱門排行'), findsOneWidget);

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('hot-ranking-list')), findsOneWidget);
  });
}

ProviderContainer _container(
  MemoryKeyValueStore store,
  _FakeSearchRepository repository,
) {
  return ProviderContainer(
    overrides: [
      keyValueStoreProvider.overrideWithValue(store),
      appBootstrapProvider.overrideWith(_NoopBootstrap.new),
      searchRepositoryProvider.overrideWithValue(repository),
    ],
  );
}

Widget _wrap(ProviderContainer container) {
  return UncontrolledProviderScope(
    container: container,
    child: MaterialApp(
      theme: AppTheme.dark(),
      locale: const Locale('zh', 'Hant'),
      localizationsDelegates: const [
        AppStrings.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppStrings.supportedLocales,
      home: const Scaffold(body: DiscoverPage()),
    ),
  );
}

class _NoopBootstrap extends AppBootstrap {
  @override
  Future<void> build() async {}
}

class _FakeSearchRepository implements SearchRepository {
  final List<SearchQuery> queries = [];

  @override
  Future<SearchResult> search(SearchQuery query) async {
    queries.add(query);
    final keyword = query.keyword.trim();
    if (keyword.isNotEmpty) {
      return SearchResult(
        films: [
          Film(
            id: 'result-1',
            title: '搜尋結果影片',
            tags: [keyword],
            durationMinutes: 24,
            artworkSeed: 2,
          ),
        ],
        query: query,
        hasMore: false,
      );
    }
    return SearchResult(
      films: [
        for (var i = 1; i <= 6; i++)
          Film(
            id: 'hot-$i',
            title: '熱門影片 $i',
            tags: const [],
            durationMinutes: 24,
            artworkSeed: i,
          ),
      ],
      query: query,
      hasMore: false,
    );
  }
}
