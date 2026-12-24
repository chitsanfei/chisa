import 'package:chisa/core/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

void main() {
  testWidgets('iOS 左边缘右滑：完成返回，中途取消保持当前页', (tester) async {
    await tester.pumpWidget(_testApp(TargetPlatform.iOS));
    await _openSecond(tester);

    // 拖到一半松手（慢速、距离不足半屏）：回弹取消，不退出当前页。
    await tester.timedDragFrom(
      const Offset(5, 300),
      const Offset(180, 0),
      const Duration(milliseconds: 700),
    );
    await tester.pumpAndSettle();
    expect(find.text('second-page'), findsOneWidget);

    // 中途反向拖回左边缘再松手：同样取消。
    final gesture = await tester.startGesture(const Offset(5, 300));
    await gesture.moveBy(const Offset(240, 0), timeStamp: const Duration(milliseconds: 120));
    await tester.pump();
    await gesture.moveBy(const Offset(-260, 0), timeStamp: const Duration(milliseconds: 300));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.text('second-page'), findsOneWidget);

    // 正常从左边缘快速右滑：完成返回。
    await tester.timedDragFrom(
      const Offset(5, 300),
      const Offset(520, 0),
      const Duration(milliseconds: 220),
    );
    await tester.pumpAndSettle();
    expect(find.text('second-page'), findsNothing);
    expect(find.text('home-page'), findsOneWidget);
  });

  testWidgets('Android 三键模式：左边缘右滑返回，短拖与中间拖动不误退', (tester) async {
    await tester.pumpWidget(_testApp(TargetPlatform.android));
    await _openSecond(tester);

    // 距离不足阈值：不返回。
    await tester.dragFrom(const Offset(5, 300), const Offset(20, 0));
    await tester.pumpAndSettle();
    expect(find.text('second-page'), findsOneWidget);

    // 从页面中间右滑：不属于左边缘，不返回。
    await tester.dragFrom(const Offset(300, 300), const Offset(300, 0));
    await tester.pumpAndSettle();
    expect(find.text('second-page'), findsOneWidget);

    // 左边缘右滑超过阈值：返回。
    await tester.dragFrom(const Offset(5, 300), const Offset(180, 0));
    await tester.pumpAndSettle();
    expect(find.text('second-page'), findsNothing);
    expect(find.text('home-page'), findsOneWidget);
  });

  testWidgets('Android 系统预测返回进行中：边缘拖动不重复触发返回', (tester) async {
    await tester.pumpWidget(_testApp(TargetPlatform.android));
    await _openSecond(tester);

    final route =
        ModalRoute.of(tester.element(find.text('second-page'))) as PageRoute<void>;
    route.handleStartBackGesture();
    await tester.pump();
    expect(route.popGestureInProgress, isTrue);

    // 系统预测返回手势进行中，左边缘再拖动不应启动第二套返回。
    await tester.dragFrom(const Offset(5, 300), const Offset(220, 0));
    await tester.pump();
    expect(find.text('second-page'), findsOneWidget);
    expect(route.popGestureInProgress, isTrue);

    // 系统手势提交后只退一层。
    route.handleCommitBackGesture();
    await tester.pumpAndSettle();
    expect(find.text('second-page'), findsNothing);
    expect(find.text('home-page'), findsOneWidget);
  });

  testWidgets('横向列表与嵌套路由：列表拖动不误退，连续返回逐层出栈', (tester) async {
    await tester.pumpWidget(_testApp(TargetPlatform.android));
    await _openSecond(tester);
    await tester.tap(find.byKey(const Key('open-nested')));
    await tester.pumpAndSettle();
    expect(find.text('nested-page'), findsOneWidget);

    // 嵌套页内的横向列表：中间拖动只滚动列表，不触发返回。
    final list = find.byKey(const Key('horizontal-list'));
    final before = tester.widget<ListView>(list).controller?.offset ??
        Scrollable.of(tester.element(list)).position.pixels;
    await tester.dragFrom(tester.getCenter(list), const Offset(-180, 0));
    await tester.pumpAndSettle();
    final after = tester.widget<ListView>(list).controller?.offset ??
        Scrollable.of(tester.element(list)).position.pixels;
    expect(after, greaterThan(before));
    expect(find.text('nested-page'), findsOneWidget);

    // 左边缘右滑：先退出嵌套页到第二页。
    await tester.dragFrom(const Offset(5, 300), const Offset(180, 0));
    await tester.pumpAndSettle();
    expect(find.text('nested-page'), findsNothing);
    expect(find.text('second-page'), findsOneWidget);

    // 再滑一次：退回首页。
    await tester.dragFrom(const Offset(5, 300), const Offset(180, 0));
    await tester.pumpAndSettle();
    expect(find.text('second-page'), findsNothing);
    expect(find.text('home-page'), findsOneWidget);
  });

  testWidgets('弹层与根页：弹层打开时边缘滑动不误退底层，根页不误退', (tester) async {
    await tester.pumpWidget(_testApp(TargetPlatform.android));
    expect(find.text('home-page'), findsOneWidget);

    // 根页左边缘右滑：没有可 pop 的路由，不崩溃也不退出。
    await tester.dragFrom(const Offset(5, 300), const Offset(220, 0));
    await tester.pumpAndSettle();
    expect(find.text('home-page'), findsOneWidget);

    await _openSecond(tester);
    await tester.tap(find.byKey(const Key('open-dialog')));
    await tester.pumpAndSettle();
    expect(find.text('dialog-body'), findsOneWidget);

    // 弹层覆盖时，底层页面的边缘检测不应触发；弹层与第二页都保持。
    await tester.dragFrom(const Offset(5, 300), const Offset(220, 0));
    await tester.pumpAndSettle();
    expect(find.text('dialog-body'), findsOneWidget);
    expect(find.text('second-page'), findsOneWidget);

    // 系统返回先关闭弹层，页面仍在。
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('dialog-body'), findsNothing);
    expect(find.text('second-page'), findsOneWidget);
  });

  testWidgets('GoRouter 嵌套设置子页：左边缘右滑回到父页并保留 Shell', (tester) async {
    final router = GoRouter(
      initialLocation: '/profile',
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (context, state, shell) => Scaffold(
            body: shell,
            bottomNavigationBar: const Text('shell-nav'),
          ),
          branches: [
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/profile',
                  builder: (context, state) => Scaffold(
                    body: TextButton(
                      key: const Key('open-settings'),
                      onPressed: () => context.push('/profile/settings'),
                      child: const Text('profile-page'),
                    ),
                  ),
                  routes: [
                    GoRoute(
                      path: 'settings',
                      builder: (context, state) =>
                          const Scaffold(body: Text('settings-page')),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      MaterialApp.router(
        theme: AppTheme.light().copyWith(platform: TargetPlatform.android),
        routerConfig: router,
      ),
    );
    await tester.tap(find.byKey(const Key('open-settings')));
    await tester.pumpAndSettle();
    expect(find.text('settings-page'), findsOneWidget);
    expect(find.text('shell-nav'), findsOneWidget);

    await tester.dragFrom(const Offset(5, 300), const Offset(180, 0));
    await tester.pumpAndSettle();
    expect(find.text('settings-page'), findsNothing);
    expect(find.text('profile-page'), findsOneWidget);
    expect(find.text('shell-nav'), findsOneWidget);
  });
}

Widget _testApp(TargetPlatform platform) => MaterialApp(
  theme: AppTheme.light().copyWith(platform: platform),
  home: const _HomePage(),
);

Future<void> _openSecond(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('open-second')));
  await tester.pumpAndSettle();
  expect(find.text('second-page'), findsOneWidget);
}

class _HomePage extends StatelessWidget {
  const _HomePage();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: TextButton(
          key: const Key('open-second'),
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const _SecondPage()),
          ),
          child: const Text('home-page'),
        ),
      ),
    );
  }
}

class _SecondPage extends StatelessWidget {
  const _SecondPage();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          TextButton(
            key: const Key('open-nested'),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const _NestedPage()),
            ),
            child: const Text('second-page'),
          ),
          TextButton(
            key: const Key('open-dialog'),
            onPressed: () => showDialog<void>(
              context: context,
              builder: (_) => const AlertDialog(content: Text('dialog-body')),
            ),
            child: const Text('show-dialog'),
          ),
        ],
      ),
    );
  }
}

class _NestedPage extends StatefulWidget {
  const _NestedPage();

  @override
  State<_NestedPage> createState() => _NestedPageState();
}

class _NestedPageState extends State<_NestedPage> {
  final _controller = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          const Text('nested-page'),
          SizedBox(
            height: 160,
            child: ListView.builder(
              key: const Key('horizontal-list'),
              controller: _controller,
              scrollDirection: Axis.horizontal,
              itemCount: 20,
              itemBuilder: (_, index) => SizedBox(
                width: 120,
                child: Center(child: Text('item-$index')),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
