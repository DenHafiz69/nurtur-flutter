import 'package:go_router/go_router.dart';

import '../../../data/services/export_service.dart';
import '../../features/album/view_models/album_view_model.dart';
import '../../features/album/views/album_screen.dart';
import '../../features/app_state/app_view_model.dart';
import '../../features/history/views/history_screen.dart';
import '../../features/home/views/home_screen.dart';
import '../../features/onboarding/views/onboarding_screen.dart';
import '../../features/settings/views/settings_screen.dart';
import '../../features/sync/view_models/sync_view_model.dart';
import '../../features/tracking/view_models/tracking_view_model.dart';
import '../../features/trends/view_models/trends_view_model.dart';
import '../../features/trends/views/trends_screen.dart';
import '../widgets/scaffold_with_nav_bar.dart';

GoRouter createAppRouter(
  AppViewModel appViewModel,
  TrackingViewModel trackingViewModel,
  TrendsViewModel trendsViewModel,
  AlbumViewModel albumViewModel,
  ExportService exportService,
  SyncViewModel syncViewModel,
) {
  return GoRouter(
    initialLocation: '/home',
    refreshListenable: appViewModel,
    redirect: (context, state) {
      if (!appViewModel.isInitialized) return null;
      final onboarded = appViewModel.settings.isOnboarded;
      final isWelcome = state.matchedLocation == '/welcome';
      if (!onboarded && !isWelcome) return '/welcome';
      if (onboarded && isWelcome) return '/home';
      return null;
    },
    routes: [
      GoRoute(
        path: '/welcome',
        builder: (context, state) => OnboardingScreen(
          appViewModel: appViewModel,
        ),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return ScaffoldWithNavBar(
            navigationShell: navigationShell,
            appViewModel: appViewModel,
            trackingViewModel: trackingViewModel,
          );
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/home',
                builder: (context, state) => HomeScreen(
                  appViewModel: appViewModel,
                  trackingViewModel: trackingViewModel,
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/album',
                builder: (context, state) => AlbumScreen(
                  appViewModel: appViewModel,
                  albumViewModel: albumViewModel,
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/history',
                builder: (context, state) => HistoryScreen(
                  appViewModel: appViewModel,
                  trackingViewModel: trackingViewModel,
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/trends',
                builder: (context, state) => TrendsScreen(
                  appViewModel: appViewModel,
                  trendsViewModel: trendsViewModel,
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/settings',
                builder: (context, state) => SettingsScreen(
                  appViewModel: appViewModel,
                  exportService: exportService,
                  syncViewModel: syncViewModel,
                ),
              ),
            ],
          ),
        ],
      ),
    ],
  );
}
