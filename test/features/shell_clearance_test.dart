import 'package:chisa/app/chisa_app.dart';
import 'package:chisa/app/router.dart';
import 'package:chisa/data/providers/download_providers.dart';
import 'package:chisa/data/providers/favorite_providers.dart';
import 'package:chisa/data/providers/home_providers.dart';
import 'package:chisa/data/providers/storage_providers.dart';
import 'package:chisa/data/repositories/local_favorite_repository.dart';
import 'package:chisa/data/repositories/mock_home_repository.dart';
import 'package:chisa/domain/entities/download_entry.dart';
import 'package:chisa/domain/entities/film.dart';
import 'package:chisa/features/age_gate/age_gate_controller.dart';
import 'package:chisa/features/discover/presentation/discover_page.dart';
import 'package:chisa/features/home/presentation/home_page.dart';
import 'package:chisa/features/library/presentation/library_page.dart';
import 'package:chisa/features/profile/presentation/profile_page.dart';
import 'package:chisa/shared/widgets/download_progress_banner.dart';
import 'package:chisa/shared/widgets/glass_nav_bar.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/memory_key_value_store.dart';

void main() {
  const height = 600.0;

  testWidgets('四个 Tab 的内容区都在导航胶囊上方结束，滚到底也不被遮挡', (tester) async {
    final store = MemoryKeyValueStore({ageGateStorageKey: 'true'});
    await _pump(tester, store);

    final navTop = _navTop(tester);
    expect(navTop, closeTo(height - 10 - kGlassNavBarHeight, 0.5));

    for (final tab in [
      (filled: Icons.home_rounded, outlined: Icons.home_outlined, label: 'home'),
      (filled: Icons.explore_rounded, outlined: Icons.explore_outlined, label: 'discover'),
      (filled: Icons.favorite_rounded, outlined: Icons.favorite_outline_rounded, label: 'library'),
      (filled: Icons.person_rounded, outlined: Icons.person_outline_rounded, label: 'profile'),
    ]) {
      final target = find.byIcon(tab.outlined).evaluate().isNotEmpty
          ? find.byIcon(tab.outlined)
          : find.byIcon(tab.filled);
      await tester.tap(target);
      await tester.pumpAndSettle();
      final content = switch (tab.label) {
        'home' => find.byType(HomePage),
        'discover' => find.byType(DiscoverPage),
        'library' => find.byType(LibraryPage),
        _ => find.byType(ProfilePage),
      };
      expect(content, findsOneWidget);
      expect(
        tester.getBottomLeft(content).dy,
        lessThanOrEqualTo(navTop + 0.1),
        reason: '${tab.label} 内容区不应延伸到底栏下方',
      );
    }

    // 进入最长的二级页（设置），滚到底：最后一个选项完整落在导航条上方。
    await tester.tap(find.byIcon(Icons.person_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('settings-entry')));
    await tester.pumpAndSettle();
    await tester.fling(
      find.byType(ListView).last,
      const Offset(0, -2400),
      2400,
    );
    await tester.pumpAndSettle();
    final lastChip = find.byKey(const ValueKey('outro-skip-30'));
    expect(lastChip, findsOneWidget);
    expect(tester.getBottomLeft(lastChip).dy, lessThanOrEqualTo(navTop - 8));
  });

  testWidgets('键盘弹起时底栏随视口上移，不压住内容也不被键盘遮挡', (tester) async {
    final store = MemoryKeyValueStore({ageGateStorageKey: 'true'});
    await _pump(tester, store);

    tester.view.viewInsets = const FakeViewPadding(bottom: 240);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();

    final visibleBottom = height - 240;
    final navBottom = tester.getBottomLeft(find.byType(GlassNavBar)).dy;
    final navTop = _navTop(tester);
    // 导航胶囊完整位于键盘上方。
    expect(navBottom, lessThanOrEqualTo(visibleBottom + 0.5));
    expect(navBottom, greaterThan(visibleBottom - 20));
    // 内容区仍在导航胶囊上方结束。
    expect(
      tester.getBottomLeft(find.byType(HomePage)).dy,
      lessThanOrEqualTo(navTop + 0.1),
    );
  });

  testWidgets('下载进度横幅出现在导航条上方，两者不重叠', (tester) async {
    final store = MemoryKeyValueStore({ageGateStorageKey: 'true'});
    await _pump(
      tester,
      store,
      downloads: const [
        DownloadEntry(
          film: Film(
            id: 'demo-1',
            title: '下載中的影片',
            tags: ['demo'],
            durationMinutes: 24,
            artworkSeed: 7,
          ),
          quality: 1080,
          status: DownloadStatus.downloading,
          bytesReceived: 40,
          totalBytes: 100,
        ),
      ],
    );

    final banner = find.byKey(const Key('download-progress-banner'));
    expect(banner, findsOneWidget);
    expect(find.byType(DownloadProgressBanner), findsOneWidget);
    final bannerRect = tester.getRect(banner);
    final navRect = tester.getRect(find.byType(GlassNavBar));
    expect(bannerRect.bottom, lessThanOrEqualTo(navRect.top - 6));
    expect(bannerRect.top, greaterThan(0));
    // 横幅只是浮层，不改变内容区在底栏上方结束的约束。
    expect(
      tester.getBottomLeft(find.byType(HomePage)).dy,
      lessThanOrEqualTo(navRect.top + 0.1),
    );
  });
}

double _navTop(WidgetTester tester) =>
    tester.getTopLeft(find.byType(GlassNavBar)).dy;

Future<void> _pump(
  WidgetTester tester,
  MemoryKeyValueStore store, {
  List<DownloadEntry> downloads = const [],
}) async {
  tester.view.physicalSize = const Size(390, 600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  appRouter.go('/');

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        keyValueStoreProvider.overrideWithValue(store),
        homeRepositoryProvider.overrideWithValue(const MockHomeRepository()),
        favoriteRepositoryProvider.overrideWithValue(
          LocalFavoriteRepository(store: MemoryKeyValueStore()),
        ),
        downloadsProvider.overrideWith(_StubDownloads.new),
        downloadsStub.overrideWithValue(downloads),
      ],
      child: const ChisaApp(),
    ),
  );
  await tester.pumpAndSettle();
}

/// 测试里给下载列表一个可控的固定值。
final downloadsStub = Provider<List<DownloadEntry>>((ref) => const []);

class _StubDownloads extends DownloadsNotifier {
  @override
  Future<List<DownloadEntry>> build() async => ref.watch(downloadsStub);
}