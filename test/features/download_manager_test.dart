import 'dart:async';
import 'dart:io';

import 'package:chisa/core/i18n/app_strings.dart';
import 'package:chisa/core/notifications/download_progress_notifier.dart';
import 'package:chisa/core/theme/app_theme.dart';
import 'package:chisa/data/downloads/download_environment.dart';
import 'package:chisa/data/downloads/download_repository.dart';
import 'package:chisa/data/providers/download_providers.dart';
import 'package:chisa/data/providers/hanime_providers.dart';
import 'package:chisa/data/providers/storage_providers.dart';
import 'package:chisa/data/providers/storage_usage_providers.dart';
import 'package:chisa/domain/entities/download_entry.dart';
import 'package:chisa/domain/entities/film.dart';
import 'package:chisa/domain/entities/film_detail.dart';
import 'package:chisa/domain/entities/stream_source.dart';
import 'package:chisa/domain/repositories/detail_repository.dart';
import 'package:chisa/features/downloads/presentation/download_manager_page.dart';
import 'package:chisa/features/library/presentation/library_page.dart';
import 'package:chisa/features/profile/presentation/profile_page.dart';
import 'package:chisa/features/profile/presentation/profile_storage_page.dart';
import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:dio/dio.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../support/memory_key_value_store.dart';

void main() {
  test('removeCompleted 删除已完成下载并保留未完成条目', () async {
    final repository = _FakeDownloadRepository([
      _entry('1', '已完成影片', DownloadStatus.completed, totalBytes: 1000),
      _entry('2', '暫停影片', DownloadStatus.paused, bytes: 400, totalBytes: 1000),
      _entry('3', '失敗影片', DownloadStatus.failed),
    ]);
    final container = _container(repository);
    addTearDown(container.dispose);

    await container.read(downloadsProvider.future);
    expect(container.read(downloadsProvider).value, hasLength(3));

    final removed = await container
        .read(downloadsProvider.notifier)
        .removeCompleted();

    expect(removed, 1);
    expect(repository.removed, ['1']);
    expect(container.read(downloadsProvider).value!.map((entry) => entry.id), [
      '2',
      '3',
    ]);
    expect(repository.saved.last.map((entry) => entry.id), ['2', '3']);
    expect(
      await container.read(downloadsProvider.notifier).removeCompleted(),
      0,
    );
    expect(repository.removed, ['1']);
  });

  testWidgets('管理页显示存储占用，清理缓存后刷新并保留下载', (tester) async {
    final repository = _FakeDownloadRepository([
      _entry('1', '已完成影片', DownloadStatus.completed, totalBytes: 1000),
      _entry('2', '暫停影片', DownloadStatus.paused, bytes: 500, totalBytes: 1000),
    ]);
    var usageLoads = 0;
    final container = ProviderContainer(
      overrides: [
        keyValueStoreProvider.overrideWithValue(MemoryKeyValueStore()),
        downloadRepositoryProvider.overrideWithValue(repository),
        downloadEnvironmentProvider.overrideWithValue(_FakeEnvironment()),
        downloadProgressNotifierProvider.overrideWithValue(
          const NoopDownloadProgressNotifier(),
        ),
        detailRepositoryProvider.overrideWithValue(_FakeDetailRepository()),
        storageUsageProvider.overrideWith((ref) async {
          usageLoads++;
          return const StorageUsage(
            imageBytes: 300,
            responseBytes: 1536,
            downloadBytes: 700,
          );
        }),
        storageCleanerProvider.overrideWith(_FakeStorageCleaner.new),
      ],
    );
    addTearDown(container.dispose);
    final cleaner =
        container.read(storageCleanerProvider) as _FakeStorageCleaner;

    await tester.pumpWidget(_wrap(container, const DownloadManagerPage()));
    await tester.pumpAndSettle();

    expect(find.text('下載管理'), findsOneWidget);
    expect(find.text('儲存佔用'), findsOneWidget);
    expect(find.text('已完成影片'), findsOneWidget);
    expect(find.text('暫停影片'), findsOneWidget);
    expect(find.text('共 2 項'), findsOneWidget);
    expect(_value(tester, 'storage-total-value'), '2.5 KB');
    expect(_value(tester, 'storage-image-value'), '300 B');
    expect(_value(tester, 'storage-response-value'), '1.5 KB');
    expect(_value(tester, 'storage-downloads-value'), '700 B');
    expect(usageLoads, 1);

    await tester.tap(find.byKey(const Key('downloads-manager-clear-caches')));
    await tester.pumpAndSettle();
    expect(find.text('清理快取？'), findsOneWidget);
    await tester.tap(find.text('清除'));
    await tester.pumpAndSettle();

    expect(cleaner.calls, 1);
    expect(find.text('快取已清理'), findsOneWidget);
    expect(find.text('已完成影片'), findsOneWidget);
    expect(find.text('暫停影片'), findsOneWidget);
    expect(repository.removed, isEmpty);
  });

  testWidgets('一键清除已完成下载，保留未完成并刷新占用', (tester) async {
    final repository = _FakeDownloadRepository([
      _entry('1', '已完成影片', DownloadStatus.completed, totalBytes: 1000),
      _entry('2', '暫停影片', DownloadStatus.paused, bytes: 500, totalBytes: 1000),
    ]);
    var usageLoads = 0;
    final container = ProviderContainer(
      overrides: [
        keyValueStoreProvider.overrideWithValue(MemoryKeyValueStore()),
        downloadRepositoryProvider.overrideWithValue(repository),
        downloadEnvironmentProvider.overrideWithValue(_FakeEnvironment()),
        downloadProgressNotifierProvider.overrideWithValue(
          const NoopDownloadProgressNotifier(),
        ),
        detailRepositoryProvider.overrideWithValue(_FakeDetailRepository()),
        storageUsageProvider.overrideWith((ref) async {
          usageLoads++;
          return const StorageUsage(downloadBytes: 700);
        }),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(_wrap(container, const DownloadManagerPage()));
    await tester.pumpAndSettle();
    expect(usageLoads, 1);

    await tester.tap(find.byKey(const Key('clear-completed-downloads')));
    await tester.pumpAndSettle();
    expect(find.text('清除已下載影片？'), findsOneWidget);
    expect(find.textContaining('1 個已下載檔案'), findsOneWidget);
    await tester.tap(find.text('清除'));
    await tester.pumpAndSettle();

    expect(repository.removed, ['1']);
    expect(find.text('已完成影片'), findsNothing);
    expect(find.text('暫停影片'), findsOneWidget);
    expect(find.text('已清除 1 個下載'), findsOneWidget);
    expect(find.text('共 1 項'), findsOneWidget);
    expect(usageLoads, greaterThan(1));
    final button = tester.widget<TextButton>(
      find.byKey(const Key('clear-completed-downloads')),
    );
    expect(button.onPressed, isNull);
  });

  testWidgets('管理页支持单项删除、暂停与恢复下载', (tester) async {
    final repository = _FakeDownloadRepository([
      _entry('1', '已完成影片', DownloadStatus.completed, totalBytes: 1000),
      _entry('2', '進行中影片', DownloadStatus.paused, bytes: 500, totalBytes: 1000),
    ], holdFirst: true);
    final container = _container(repository);
    addTearDown(container.dispose);

    await tester.pumpWidget(_wrap(container, const DownloadManagerPage()));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('download-remove-1')));
    await tester.pumpAndSettle();
    expect(repository.removed, ['1']);
    expect(find.text('已完成影片'), findsNothing);
    expect(find.text('共 1 項'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('download-action-2')));
    await tester.pump(const Duration(milliseconds: 20));
    expect(repository.downloadCalls, 1);
    expect(
      container.read(downloadsProvider).value!.single.status,
      DownloadStatus.downloading,
    );

    await tester.tap(find.byKey(const ValueKey('download-action-2')));
    await tester.pump(const Duration(milliseconds: 20));
    expect(
      container.read(downloadsProvider).value!.single.status,
      DownloadStatus.paused,
    );
    repository.release();
    await tester.pump(const Duration(milliseconds: 20));
    expect(
      container.read(downloadsProvider).value!.single.status,
      DownloadStatus.paused,
    );

    await tester.tap(find.byKey(const ValueKey('download-action-2')));
    await tester.pump(const Duration(milliseconds: 20));
    await tester.pumpAndSettle();
    expect(repository.downloadCalls, 2);
    expect(
      container.read(downloadsProvider).value!.single.status,
      DownloadStatus.completed,
    );
  });

  testWidgets('从收藏库下载标签与我的存储卡片都能进入管理页', (tester) async {
    final repository = _FakeDownloadRepository([
      _entry('1', '已完成影片', DownloadStatus.completed, totalBytes: 1000),
    ]);
    final container = ProviderContainer(
      overrides: [
        keyValueStoreProvider.overrideWithValue(MemoryKeyValueStore()),
        downloadRepositoryProvider.overrideWithValue(repository),
        downloadEnvironmentProvider.overrideWithValue(_FakeEnvironment()),
        downloadProgressNotifierProvider.overrideWithValue(
          const NoopDownloadProgressNotifier(),
        ),
        detailRepositoryProvider.overrideWithValue(_FakeDetailRepository()),
        storageUsageProvider.overrideWith(
          (ref) async => const StorageUsage(downloadBytes: 700),
        ),
      ],
    );
    addTearDown(container.dispose);

    final router = GoRouter(
      initialLocation: '/library',
      routes: [
        GoRoute(
          path: '/library',
          builder: (context, state) => const LibraryPage(),
        ),
        GoRoute(
          path: '/profile',
          builder: (context, state) => const Scaffold(body: ProfilePage()),
        ),
        GoRoute(
          path: '/profile/storage',
          builder: (context, state) => const ProfileStoragePage(),
        ),
        GoRoute(
          path: '/downloads',
          builder: (context, state) => const DownloadManagerPage(),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(_wrapRouter(container, router));
    await tester.pumpAndSettle();

    await tester.tap(find.text('下載 1'));
    await tester.pumpAndSettle();
    final manage = find.byKey(const Key('open-download-manager'));
    expect(manage, findsOneWidget);
    await tester.tap(manage);
    await tester.pumpAndSettle();
    expect(find.byType(DownloadManagerPage), findsOneWidget);

    router.go('/profile');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('storage-entry')));
    await tester.pumpAndSettle();
    final profileManage = find.byKey(const Key('profile-manage-downloads'));
    await tester.scrollUntilVisible(
      profileManage,
      400,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(profileManage);
    await tester.pumpAndSettle();
    expect(find.byType(DownloadManagerPage), findsOneWidget);
  });
}

ProviderContainer _container(DownloadRepository repository) {
  return ProviderContainer(
    overrides: [
      keyValueStoreProvider.overrideWithValue(MemoryKeyValueStore()),
      downloadRepositoryProvider.overrideWithValue(repository),
      downloadEnvironmentProvider.overrideWithValue(_FakeEnvironment()),
      downloadProgressNotifierProvider.overrideWithValue(
        const NoopDownloadProgressNotifier(),
      ),
      detailRepositoryProvider.overrideWithValue(_FakeDetailRepository()),
    ],
  );
}

DownloadEntry _entry(
  String id,
  String title,
  DownloadStatus status, {
  int bytes = 0,
  int totalBytes = 0,
}) {
  return DownloadEntry(
    film: Film(
      id: id,
      title: title,
      tags: const ['奇幻'],
      durationMinutes: 24,
      artworkSeed: 1,
    ),
    quality: 720,
    status: status,
    bytesReceived: bytes,
    totalBytes: totalBytes,
  );
}

String? _value(WidgetTester tester, String key) {
  return tester.widget<Text>(find.byKey(Key(key))).data;
}

Widget _wrap(ProviderContainer container, Widget home) {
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
      home: home,
    ),
  );
}

Widget _wrapRouter(ProviderContainer container, GoRouter router) {
  return UncontrolledProviderScope(
    container: container,
    child: MaterialApp.router(
      theme: AppTheme.dark(),
      locale: const Locale('zh', 'Hant'),
      localizationsDelegates: const [
        AppStrings.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppStrings.supportedLocales,
      routerConfig: router,
    ),
  );
}

class _FakeEnvironment implements DownloadEnvironment {
  @override
  Future<int?> freeBytes() async => 10 * 1024 * 1024 * 1024;

  @override
  Future<bool> isWifi() async => true;

  @override
  Future<int?> probeSize(String url) async => 1000;
}

class _FakeStorageCleaner extends StorageCleaner {
  _FakeStorageCleaner(super.ref);

  int calls = 0;

  @override
  Future<void> clearCaches() async {
    calls++;
  }
}

class _FakeDownloadRepository extends DownloadRepository {
  _FakeDownloadRepository(this._initial, {this.holdFirst = false})
    : super(
        store: MemoryKeyValueStore(),
        directory: () async => Directory.systemTemp,
      );

  final List<DownloadEntry> _initial;
  final bool holdFirst;
  final List<String> removed = [];
  final List<List<DownloadEntry>> saved = [];
  int downloadCalls = 0;
  Completer<void>? _held;

  @override
  Future<List<DownloadEntry>> load() async => List.of(_initial);

  @override
  Future<void> save(List<DownloadEntry> entries) async {
    saved.add(List.of(entries));
  }

  @override
  Future<void> remove(DownloadEntry entry) async {
    removed.add(entry.id);
  }

  @override
  Future<DownloadEntry> download(
    DownloadEntry entry, {
    required String url,
    required CancelToken cancelToken,
    DownloadProgressCallback? onProgress,
  }) async {
    downloadCalls++;
    onProgress?.call(1000, 1000, throttled: false);
    if (holdFirst && downloadCalls == 1) {
      final held = Completer<void>();
      _held = held;
      await held.future;
    }
    if (cancelToken.isCancelled) {
      throw DioException.requestCancelled(
        requestOptions: RequestOptions(path: url),
        reason: 'paused',
      );
    }
    return entry.copyWith(
      status: DownloadStatus.completed,
      bytesReceived: 1000,
      totalBytes: 1000,
      clearError: true,
    );
  }

  void release() {
    final held = _held;
    if (held != null && !held.isCompleted) held.complete();
  }
}

class _FakeDetailRepository implements DetailRepository {
  @override
  Future<FilmDetail> fetchDetail(String videoId, {bool refresh = false}) async {
    return FilmDetail(
      film: Film(
        id: videoId,
        title: '測試影片',
        tags: const [],
        durationMinutes: 24,
        artworkSeed: 1,
      ),
      sources: const [
        StreamSource(url: 'https://cdn.test/video-720p.mp4', quality: 720),
      ],
    );
  }
}
