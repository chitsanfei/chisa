import 'package:chisa/app/chisa_app.dart';
import 'package:chisa/app/error_handling.dart';
import 'package:chisa/app/local_error_view.dart';
import 'package:chisa/app/router.dart';
import 'package:chisa/core/session/session_recovery.dart';
import 'package:chisa/data/providers/favorite_providers.dart';
import 'package:chisa/data/providers/home_providers.dart';
import 'package:chisa/data/providers/storage_providers.dart';
import 'package:chisa/data/repositories/local_favorite_repository.dart';
import 'package:chisa/data/repositories/mock_home_repository.dart';
import 'package:chisa/features/age_gate/age_gate_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/memory_key_value_store.dart';

void main() {
  MemoryKeyValueStore storeWith({String? lastRoute}) {
    return MemoryKeyValueStore({
      ageGateStorageKey: 'true',
      SessionRecoveryNotifier.storageKey: SessionSnapshot(
        startedAt: DateTime.utc(2026, 12, 6, 12),
        lastRoute: lastRoute,
      ).encode(),
    });
  }

  Future<void> pumpApp(WidgetTester tester, MemoryKeyValueStore store) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          keyValueStoreProvider.overrideWithValue(store),
          homeRepositoryProvider.overrideWithValue(const MockHomeRepository()),
          favoriteRepositoryProvider.overrideWithValue(
            LocalFavoriteRepository(store: MemoryKeyValueStore()),
          ),
        ],
        child: const ChisaApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  setUp(() {
    appRouter.go('/');
  });

  testWidgets('残留会话提示继续上次，并回到上次页面', (tester) async {
    await pumpApp(tester, storeWith(lastRoute: '/library'));

    expect(find.text('上次异常退出'), findsOneWidget);
    expect(find.text('重新开始'), findsOneWidget);

    await tester.tap(find.text('继续上次'));
    await tester.pumpAndSettle();

    expect(find.text('上次异常退出'), findsNothing);
    expect(
      appRouter.routerDelegate.currentConfiguration.uri.toString(),
      '/library',
    );
  });

  testWidgets('重新开始回到首页并收起提示', (tester) async {
    appRouter.go('/library');
    await pumpApp(tester, storeWith(lastRoute: '/library'));

    await tester.tap(find.text('重新开始'));
    await tester.pumpAndSettle();

    expect(find.text('上次异常退出'), findsNothing);
    expect(appRouter.routerDelegate.currentConfiguration.uri.toString(), '/');
    expect(find.text('chisa'), findsOneWidget);
  });

  testWidgets('本地错误页提供返回与回首页', (tester) async {
    var back = 0;
    var home = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: LocalErrorView(onBack: () => back++, onHome: () => home++),
      ),
    );

    expect(find.text('这个页面暂时无法显示'), findsOneWidget);
    await tester.tap(find.text('返回上一页'));
    await tester.tap(find.text('回到首页'));
    expect(back, 1);
    expect(home, 1);
  });

  testWidgets('页面构建异常落到本地错误页', (tester) async {
    final previousBuilder = ErrorWidget.builder;
    final previousOnError = FlutterError.onError;
    installErrorHandlers();
    addTearDown(() {
      ErrorWidget.builder = previousBuilder;
      FlutterError.onError = previousOnError;
    });

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(builder: (context) => throw StateError('boom')),
      ),
    );

    expect(tester.takeException(), isA<StateError>());
    expect(find.text('这个页面暂时无法显示'), findsOneWidget);
    expect(find.text('回到首页'), findsOneWidget);
  });
}
