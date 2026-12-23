import 'package:chisa/app/chisa_app.dart';
import 'package:chisa/app/router.dart';
import 'package:chisa/data/providers/favorite_providers.dart';
import 'package:chisa/data/providers/hanime_providers.dart';
import 'package:chisa/data/providers/home_providers.dart';
import 'package:chisa/data/providers/storage_providers.dart';
import 'package:chisa/data/repositories/local_favorite_repository.dart';
import 'package:chisa/data/repositories/local_history_repository.dart';
import 'package:chisa/data/repositories/mock_home_repository.dart';
import 'package:chisa/domain/entities/film.dart';
import 'package:chisa/domain/entities/film_detail.dart';
import 'package:chisa/domain/entities/watch_history_entry.dart';
import 'package:chisa/domain/repositories/detail_repository.dart';
import 'package:chisa/features/age_gate/age_gate_controller.dart';
import 'package:chisa/features/player/presentation/player_page.dart';
import 'package:chisa/shared/widgets/continue_card.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/memory_key_value_store.dart';

void main() {
  Film film(String id) => Film(
    id: id,
    title: '影片 $id',
    tags: const [],
    durationMinutes: 30,
    artworkSeed: int.parse(id),
  );

  testWidgets('首页把最近未看完的 6 条历史放在最前，点击带 t 续播', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    appRouter.go('/');

    final store = MemoryKeyValueStore({ageGateStorageKey: 'true'});
    final history = LocalHistoryRepository(store: store);
    for (var i = 1; i <= 8; i++) {
      await history.upsert(
        WatchHistoryEntry(
          film: film('$i'),
          position: Duration(minutes: 5 + i),
          duration: const Duration(minutes: 30),
          updatedAt: DateTime.utc(2026, 12, 15),
        ),
      );
    }
    // 最近一条已看完，不应出现在继续观看里。
    await history.upsert(
      WatchHistoryEntry(
        film: film('9'),
        position: const Duration(minutes: 30),
        duration: const Duration(minutes: 30),
        updatedAt: DateTime.utc(2026, 12, 15),
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          keyValueStoreProvider.overrideWithValue(store),
          homeRepositoryProvider.overrideWithValue(const MockHomeRepository()),
          favoriteRepositoryProvider.overrideWithValue(
            LocalFavoriteRepository(store: MemoryKeyValueStore()),
          ),
          detailRepositoryProvider.overrideWithValue(
            _ThrowingDetailRepository(),
          ),
        ],
        child: const ChisaApp(),
      ),
    );
    await tester.pumpAndSettle();

    final cards = tester.widgetList<ContinueCard>(find.byType(ContinueCard));
    expect(cards, hasLength(6));
    expect(cards.first.film.id, '8');
    expect(cards.first.film.title, '影片 8');
    expect(cards.first.film.progress, closeTo(13 / 30, 1e-9));
    // 头图按钮（已本地化）和 mock 泳道标题各一处。
    expect(find.text('繼續觀看'), findsOneWidget);
    expect(find.text('继续观看'), findsOneWidget);

    await tester.tap(find.byType(ContinueCard).first);
    await tester.pumpAndSettle();

    // push 不改变 base location，直接看播放页拿到的 videoId 与续播秒数。
    final player = tester.widget<PlayerPage>(find.byType(PlayerPage));
    expect(player.videoId, '8');
    expect(player.initialPosition, const Duration(minutes: 13));

    // 播放页在测试里没有详情源，回到首页收尾，避免后台请求继续跑。
    appRouter.go('/');
    await tester.pumpAndSettle();
    expect(find.byType(PlayerPage), findsNothing);
    expect(tester.takeException(), isNull);
  });
}

class _ThrowingDetailRepository implements DetailRepository {
  @override
  Future<FilmDetail> fetchDetail(String videoId, {bool refresh = false}) {
    return Future<FilmDetail>.error(StateError('offline'));
  }
}
