import 'package:chisa/core/theme/app_colors.dart';
import 'package:chisa/core/theme/app_theme.dart';
import 'package:chisa/data/providers/favorite_providers.dart';
import 'package:chisa/data/providers/history_providers.dart';
import 'package:chisa/data/repositories/local_favorite_repository.dart';
import 'package:chisa/data/repositories/local_history_repository.dart';
import 'package:chisa/domain/entities/film.dart';
import 'package:chisa/features/library/presentation/library_page.dart';
import 'package:chisa/shared/widgets/favorite_button.dart';
import 'package:chisa/shared/widgets/poster_card.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/memory_key_value_store.dart';

void main() {
  const film = Film(
    id: '1',
    title: '影片 1',
    tags: ['3DCG'],
    durationMinutes: 20,
    artworkSeed: 1,
    durationLabel: '20:00',
    uploader: '社团',
  );

  ProviderContainer containerFor(MemoryKeyValueStore store) {
    return ProviderContainer(
      overrides: [
        favoriteRepositoryProvider.overrideWithValue(
          LocalFavoriteRepository(
            store: store,
            clock: () => DateTime.utc(2026, 12, 6, 12),
          ),
        ),
        historyRepositoryProvider.overrideWithValue(
          LocalHistoryRepository(
            store: store,
            clock: () => DateTime.utc(2026, 12, 6, 12),
          ),
        ),
      ],
    );
  }

  Widget wrap(ProviderContainer container, Widget child) {
    return UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(backgroundColor: AppColors.dark.background, body: child),
      ),
    );
  }

  testWidgets('收藏页：空态 → 列表 → 取消收藏回到空态', (tester) async {
    final container = containerFor(MemoryKeyValueStore());
    addTearDown(container.dispose);

    await tester.pumpWidget(wrap(container, const LibraryPage()));
    await tester.pumpAndSettle();

    expect(find.text('收藏夾還空著'), findsOneWidget);

    await container.read(favoritesProvider.notifier).toggle(film);
    await tester.pumpAndSettle();

    expect(find.text('影片 1'), findsOneWidget);
    expect(find.text('3DCG'), findsOneWidget);
    expect(find.text('20:00 · 社团'), findsOneWidget);
    expect(find.text('收藏 1'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.bookmark_remove_outlined));
    await tester.pumpAndSettle();

    expect(find.text('收藏夾還空著'), findsOneWidget);
    expect(container.read(isFavoriteProvider('1')), isFalse);
    expect(await container.read(favoritesProvider.future), isEmpty);
  });

  testWidgets('历史页显示继续观看进度并可删除', (tester) async {
    final container = containerFor(MemoryKeyValueStore());
    addTearDown(container.dispose);

    await container
        .read(historyProvider.notifier)
        .record(
          film: film,
          position: const Duration(minutes: 6),
          duration: const Duration(minutes: 20),
        );

    await tester.pumpWidget(wrap(container, const LibraryPage()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('歷史 1'));
    await tester.pumpAndSettle();

    expect(find.text('影片 1'), findsOneWidget);
    expect(find.text('继续观看 · 剩 14:00'), findsOneWidget);
    expect(find.text('歷史 1'), findsOneWidget);
    expect(find.text('收藏 0'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();

    expect(find.text('還沒有觀看記錄'), findsOneWidget);
    expect(await container.read(historyProvider.future), isEmpty);
  });

  testWidgets('海报卡角标显示收藏状态并可切换', (tester) async {
    final container = containerFor(MemoryKeyValueStore());
    addTearDown(container.dispose);

    await tester.pumpWidget(
      wrap(
        container,
        Center(
          child: SizedBox(
            width: 160,
            child: PosterCard(film: film, onTap: () {}),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.bookmark_add_outlined), findsOneWidget);
    expect(find.byIcon(Icons.bookmark_rounded), findsNothing);

    await tester.tap(find.byIcon(Icons.bookmark_add_outlined));
    await tester.pumpAndSettle();

    expect(container.read(isFavoriteProvider('1')), isTrue);
    expect(find.byIcon(Icons.bookmark_rounded), findsOneWidget);

    await tester.tap(find.byIcon(Icons.bookmark_rounded));
    await tester.pumpAndSettle();

    expect(container.read(isFavoriteProvider('1')), isFalse);
    expect(find.byIcon(Icons.bookmark_add_outlined), findsOneWidget);
  });

  testWidgets('详情页收藏按钮切换并提示', (tester) async {
    final container = containerFor(MemoryKeyValueStore());
    addTearDown(container.dispose);

    await tester.pumpWidget(
      wrap(container, const Center(child: FavoriteButton(film: film))),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.bookmark_add_outlined));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(container.read(isFavoriteProvider('1')), isTrue);
    expect(find.text('已加入收藏'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.bookmark_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(container.read(isFavoriteProvider('1')), isFalse);
    expect(find.text('已取消收藏'), findsOneWidget);
  });
}
