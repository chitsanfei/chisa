import 'package:go_router/go_router.dart';

import '../features/about/presentation/about_page.dart';
import '../features/detail/presentation/film_detail_page.dart';
import '../features/discover/presentation/discover_page.dart';
import '../features/downloads/presentation/download_manager_page.dart';
import '../features/home/presentation/home_page.dart';
import '../features/library/presentation/library_page.dart';
import '../features/player/presentation/player_page.dart';
import '../features/profile/presentation/profile_page.dart';
import '../features/profile/presentation/profile_settings_page.dart';
import '../features/profile/presentation/profile_storage_page.dart';
import '../features/stats/presentation/watch_stats_page.dart';
import 'app_shell.dart';
import 'navigator_key.dart';

/// 四个 Tab 各自保留导航栈，切换时不做重建。
/// 详情与播放放在 Shell 之外，避免底部导航压住画面。
final GoRouter appRouter = GoRouter(
  navigatorKey: appNavigatorKey,
  initialLocation: '/',
  routes: [
    GoRoute(
      path: '/watch/:id/play',
      builder: (context, state) {
        final seconds = int.tryParse(state.uri.queryParameters['t'] ?? '');
        return PlayerPage(
          videoId: state.pathParameters['id']!,
          initialPosition: seconds == null ? null : Duration(seconds: seconds),
        );
      },
    ),
    GoRoute(
      path: '/watch/:id',
      builder: (context, state) =>
          FilmDetailPage(videoId: state.pathParameters['id']!),
    ),
    GoRoute(
      path: '/stats',
      builder: (context, state) => const WatchStatsPage(),
    ),
    GoRoute(
      path: '/downloads',
      builder: (context, state) => const DownloadManagerPage(),
    ),
    GoRoute(path: '/about', builder: (context, state) => const AboutPage()),
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) {
        return AppShell(navigationShell: navigationShell);
      },
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(path: '/', builder: (context, state) => const HomePage()),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/discover',
              builder: (context, state) => const DiscoverPage(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/library',
              builder: (context, state) => const LibraryPage(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/profile',
              builder: (context, state) => const ProfilePage(),
              routes: [
                GoRoute(
                  path: 'settings',
                  builder: (context, state) => const ProfileSettingsPage(),
                ),
                GoRoute(
                  path: 'storage',
                  builder: (context, state) => const ProfileStoragePage(),
                ),
              ],
            ),
          ],
        ),
      ],
    ),
  ],
);
