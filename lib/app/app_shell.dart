import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../shared/widgets/ambient_background.dart';
import '../shared/widgets/download_progress_banner.dart';
import '../shared/widgets/glass_nav_bar.dart';

/// 全局壳层：氛围背景 + 四个 Tab + 悬浮玻璃导航条。
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    final clearance = glassNavBarClearance(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      extendBody: true,
      body: Stack(
        children: [
          const Positioned.fill(child: AmbientBackground()),
          // Tab 内容区在导航胶囊上方结束：列表滚到底部时最后一项完整可见，
          // 不再被玻璃底栏遮住；底栏后方露出的是同一层氛围背景。
          Positioned.fill(
            child: Padding(
              padding: EdgeInsets.only(bottom: clearance),
              child: navigationShell,
            ),
          ),
          Positioned(
            left: 14,
            right: 14,
            bottom: clearance + 6,
            child: DownloadProgressBanner(
              onTap: () => navigationShell.goBranch(2),
            ),
          ),
          Positioned(
            left: 14,
            right: 14,
            bottom: 0,
            child: SafeArea(
              top: false,
              minimum: const EdgeInsets.only(bottom: 10),
              child: GlassNavBar(
                currentIndex: navigationShell.currentIndex,
                onTap: (index) => navigationShell.goBranch(
                  index,
                  initialLocation: index == navigationShell.currentIndex,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
