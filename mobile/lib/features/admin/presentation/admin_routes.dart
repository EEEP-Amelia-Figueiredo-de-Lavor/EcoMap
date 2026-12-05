import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import 'admin_home_screen.dart';
import 'admin_points_screen.dart';
import 'approvals_screen.dart';
import 'contents_screen.dart';
import 'review_screen.dart';
import 'system_screens.dart';
import 'users_screen.dart';
import 'waste_categories_screen.dart';

/// Rotas da área administrativa (`/admin/...`). O acesso (perfil
/// administrativo + 2FA) é verificado no redirecionamento do roteador.
final adminRoute = GoRoute(
  path: Routes.admin,
  builder: (_, _) => const AdminHomeScreen(),
  routes: [
    GoRoute(
      path: 'approvals',
      builder: (_, _) => const ApprovalsScreen(),
      routes: [
        GoRoute(
          path: ':uuid',
          builder: (_, state) =>
              ReviewScreen(uuid: state.pathParameters['uuid']!),
        ),
      ],
    ),
    GoRoute(
      path: 'points',
      builder: (_, _) => const AdminPointsScreen(),
      routes: [
        GoRoute(path: 'new', builder: (_, _) => const PointEditorScreen()),
        GoRoute(
          path: ':uuid',
          builder: (_, state) =>
              PointEditorScreen(uuid: state.pathParameters['uuid']),
        ),
      ],
    ),
    GoRoute(
      path: 'waste-categories',
      builder: (_, _) => const WasteCategoriesScreen(),
    ),
    GoRoute(path: 'contents', builder: (_, _) => const ContentsScreen()),
    GoRoute(
      path: 'content-categories',
      builder: (_, _) => const ContentCategoriesScreen(),
    ),
    GoRoute(path: 'users', builder: (_, _) => const UsersScreen()),
    GoRoute(path: 'admins', builder: (_, _) => const AdminsScreen()),
    GoRoute(path: 'activity', builder: (_, _) => const ActivityLogScreen()),
    GoRoute(path: 'settings', builder: (_, _) => const SettingsScreen()),
    GoRoute(path: 'statistics', builder: (_, _) => const StatisticsScreen()),
  ],
);
