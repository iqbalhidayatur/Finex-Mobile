import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../controllers/auth_controller.dart';
import '../pages/analytics_page.dart';
import '../pages/dashboard_page.dart';
import '../pages/login_page.dart';
import '../pages/management_page.dart';
import '../pages/register_page.dart';
import '../pages/report_page.dart';
import '../pages/settings_page.dart';
import '../widgets/main_shell.dart';

abstract class AppRoutes {
  static const login = '/login';
  static const register = '/register';
  static const dashboard = '/dashboard';
  static const report = '/report';
  static const management = '/management';
  static const analytics = '/analytics';
  static const settings = '/settings';
}

final GoRouter appRouter = GoRouter(
  initialLocation: AppRoutes.login,
  refreshListenable: AuthController.shared,
  redirect: (context, state) {
    final loggedIn = AuthController.shared.isAuthenticated;
    final location = state.matchedLocation;
    final isAuthRoute =
        location == AppRoutes.login || location == AppRoutes.register;

    if (!loggedIn && !isAuthRoute) {
      return AppRoutes.login;
    }
    if (loggedIn && isAuthRoute) {
      return AppRoutes.dashboard;
    }
    return null;
  },
  routes: [
    GoRoute(
      path: AppRoutes.login,
      name: 'login',
      builder: (context, state) => const LoginPage(),
    ),
    GoRoute(
      path: AppRoutes.register,
      name: 'register',
      builder: (context, state) => const RegisterPage(),
    ),
    GoRoute(
      path: AppRoutes.settings,
      name: 'settings',
      builder: (context, state) => const SettingsPage(),
    ),
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) {
        return MainShell(navigationShell: navigationShell);
      },
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppRoutes.dashboard,
              name: 'dashboard',
              pageBuilder: (context, state) =>
                  const NoTransitionPage(child: DashboardPage()),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppRoutes.report,
              name: 'report',
              pageBuilder: (context, state) =>
                  const NoTransitionPage(child: ReportPage()),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppRoutes.management,
              name: 'management',
              pageBuilder: (context, state) =>
                  const NoTransitionPage(child: ManagementPage()),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppRoutes.analytics,
              name: 'analytics',
              pageBuilder: (context, state) =>
                  const NoTransitionPage(child: AnalyticsPage()),
            ),
          ],
        ),
      ],
    ),
  ],
  errorBuilder: (context, state) => Scaffold(
    backgroundColor: Colors.white,
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Halaman tidak ditemukan',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(state.uri.toString()),
          const SizedBox(height: 16),
          TextButton(
            onPressed: () => context.go(AppRoutes.dashboard),
            child: const Text('Kembali ke Dashboard'),
          ),
        ],
      ),
    ),
  ),
);
