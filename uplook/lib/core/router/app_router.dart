import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/camera/camera_screen.dart';
import '../../features/goal/goal_screen.dart';
import '../../features/history/history_detail_screen.dart';
import '../../features/history/history_screen.dart';
import '../../features/home/home_screen.dart';
import '../../features/navigation/guidance_intro_screen.dart';
import '../../features/navigation/navigation_screen.dart';
import '../../features/route_setup/route_setup_screen.dart';
import '../../features/settings/settings_screen.dart';
import '../widgets/uplook_bottom_nav.dart';

abstract final class AppRoutes {
  static const history = '/history';
  static const map = '/map';
  static const settings = '/settings';
  static const routeSetup = '/route-setup';
  static const guidanceIntro = '/guidance-intro';
  static const navigation = '/navigation';
  static const camera = '/camera';
  static const goal = '/goal';
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    initialLocation: AppRoutes.map,
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return _TabShell(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.history,
                builder: (context, state) => const HistoryScreen(),
                routes: [
                  GoRoute(
                    path: ':tripId',
                    builder: (context, state) => HistoryDetailScreen(
                      tripId: state.pathParameters['tripId'] ?? '',
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.map,
                builder: (context, state) => const HomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.settings,
                builder: (context, state) => const SettingsScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: AppRoutes.routeSetup,
        builder: (context, state) => const RouteSetupScreen(),
      ),
      GoRoute(
        path: AppRoutes.guidanceIntro,
        builder: (context, state) => const GuidanceIntroScreen(),
      ),
      GoRoute(
        path: AppRoutes.navigation,
        builder: (context, state) => const NavigationScreen(),
      ),
      GoRoute(
        path: AppRoutes.camera,
        builder: (context, state) => const CameraScreen(),
      ),
      GoRoute(
        path: AppRoutes.goal,
        builder: (context, state) => const GoalScreen(),
      ),
    ],
  );

  ref.onDispose(router.dispose);
  return router;
});

class _TabShell extends StatelessWidget {
  const _TabShell({required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: UplookBottomNav(
        currentIndex: navigationShell.currentIndex,
        onTap: (index) {
          navigationShell.goBranch(
            index,
            initialLocation: index == navigationShell.currentIndex,
          );
        },
      ),
    );
  }
}
