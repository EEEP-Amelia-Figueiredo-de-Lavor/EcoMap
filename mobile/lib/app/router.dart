import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/material.dart';

import '../core/theme/eco_icons.dart';

import '../core/widgets/layout.dart';
import '../core/widgets/states.dart';
import '../features/admin/presentation/admin_routes.dart';
import '../features/auth/presentation/force_password_screen.dart';
import '../features/auth/presentation/forgot_password_screen.dart';
import '../features/auth/presentation/unlock_account_screen.dart';
import '../features/auth/presentation/legal_screen.dart';
import '../features/auth/presentation/login_screen.dart';
import '../features/auth/presentation/register_screen.dart';
import '../features/auth/presentation/session.dart';
import '../features/auth/presentation/two_factor_screen.dart';
import '../features/auth/presentation/verify_email_screen.dart';
import '../features/content/presentation/article_screen.dart';
import '../features/content/presentation/learn_screen.dart';
import '../features/map/domain/models.dart';
import '../features/map/presentation/accepted_types_screen.dart';
import '../features/map/presentation/home_screen.dart';
import '../features/map/presentation/points_map_screen.dart';
import '../features/profile/presentation/delete_account_screen.dart';
import '../features/profile/presentation/devices_screen.dart';
import '../features/profile/presentation/edit_profile_screen.dart';
import '../features/profile/presentation/change_password_screen.dart';
import '../features/profile/presentation/privacy_screen.dart';
import '../features/profile/presentation/profile_screen.dart';
import '../features/profile/presentation/security_screen.dart';
import '../features/profile/presentation/two_factor_setup_screen.dart';
import '../features/suggestions/presentation/my_suggestions_screen.dart';
import '../features/suggestions/presentation/suggest_point_screen.dart';
import '../features/suggestions/presentation/suggestion_detail_screen.dart';
import 'routes.dart';
import '../core/theme/palette.dart';

/// Repassa as mudanças da sessão para o `refreshListenable` do roteador.
class _SessionListenable extends ChangeNotifier {
  void ping() => notifyListeners();
}

/// Decide para onde mandar o usuário conforme a sessão.
@visibleForTesting
String? redirectFor(SessionState session, String path) {
  switch (session.status) {
    case SessionStatus.loading:
      return path == Routes.splash ? null : Routes.splash;
    case SessionStatus.signedOut:
      return Routes.isPublic(path) ? null : Routes.login;
    case SessionStatus.signedIn:
      final user = session.user!;
      if (user.mustChangePassword) {
        return path == Routes.forcePassword ? null : Routes.forcePassword;
      }
      if (path == Routes.forcePassword) return Routes.home;
      if (session.justRegistered && !user.emailVerified) {
        if (Routes.isAuthFlow(path)) return Routes.verifyEmail;
        return null;
      }
      if (Routes.isAuthFlow(path)) return Routes.home;
      // Área administrativa: só para perfis administrativos, depois do 2FA.
      if (path.startsWith(Routes.admin)) {
        if (!user.isAdmin) return Routes.profile;
        if (!user.twoFactorEnabled) return '${Routes.twoFactorSetup}?admin=1';
      }
      return null;
  }
}

final routerProvider = Provider<GoRouter>((ref) {
  final listenable = _SessionListenable();
  ref.listen(sessionProvider, (_, _) => listenable.ping());
  ref.onDispose(listenable.dispose);

  return GoRouter(
    initialLocation: Routes.splash,
    refreshListenable: listenable,
    redirect: (context, state) =>
        redirectFor(ref.read(sessionProvider), state.uri.path),
    errorBuilder: (context, state) => EcoPage(
      title: 'Página não encontrada',
      children: [
        StateMessage(
          icon: PhosphorIconsRegular.compass,
          message: 'Esta página não existe.',
          actionLabel: 'Ir para o início',
          onAction: () => context.go(Routes.home),
        ),
      ],
    ),
    routes: [
      GoRoute(path: Routes.splash, builder: (_, _) => const _Splash()),
      GoRoute(path: Routes.login, builder: (_, _) => const LoginScreen()),
      GoRoute(path: Routes.register, builder: (_, _) => const RegisterScreen()),
      GoRoute(
        path: Routes.verifyEmail,
        builder: (_, _) => const VerifyEmailScreen(),
      ),
      GoRoute(
        path: Routes.unlockAccount,
        builder: (_, state) =>
            UnlockAccountScreen(identifier: state.extra as String?),
      ),
      GoRoute(
        path: Routes.forgotPassword,
        builder: (_, _) => const ForgotPasswordScreen(),
      ),
      GoRoute(
        path: Routes.twoFactor,
        builder: (_, state) =>
            TwoFactorScreen(challenge: state.extra as String?),
      ),
      GoRoute(
        path: '${Routes.legal}/:document',
        builder: (_, state) =>
            LegalScreen(document: state.pathParameters['document']!),
      ),
      GoRoute(
        path: Routes.forcePassword,
        builder: (_, _) => const ForcePasswordScreen(),
      ),
      GoRoute(path: Routes.home, builder: (_, _) => const HomeScreen()),
      GoRoute(
        path: Routes.chooseWaste,
        builder: (_, _) => const HomeScreen(choosing: true),
      ),
      GoRoute(
        path: '${Routes.points}/:slug',
        builder: (_, state) {
          final extra = state.extra;
          final args = extra is PointsRouteArgs ? extra : null;
          return PointsMapScreen(
            slug: state.pathParameters['slug']!,
            category: extra is WasteCategory ? extra : args?.category,
            focusPoint: args?.focusPoint,
            center: args?.center,
          );
        },
      ),
      GoRoute(
        path: '${Routes.acceptedTypes}/:uuid',
        builder: (_, state) {
          final extra = state.extra;
          return AcceptedTypesScreen(
            uuid: state.pathParameters['uuid']!,
            point: extra is CollectionPoint ? extra : null,
          );
        },
      ),
      GoRoute(
        path: Routes.learn,
        builder: (_, state) =>
            LearnScreen(initialSearch: state.uri.queryParameters['search']),
        routes: [
          GoRoute(
            path: ':slug',
            builder: (_, state) =>
                ArticleScreen(slug: state.pathParameters['slug']!),
          ),
        ],
      ),
      GoRoute(
        path: Routes.profile,
        builder: (_, _) => const ProfileScreen(),
        routes: [
          GoRoute(path: 'edit', builder: (_, _) => const EditProfileScreen()),
          GoRoute(
            path: 'security',
            builder: (_, _) => const SecurityScreen(),
            routes: [
              GoRoute(
                path: 'password',
                builder: (_, _) => const ChangePasswordScreen(),
              ),
              GoRoute(
                path: 'devices',
                builder: (_, _) => const DevicesScreen(),
              ),
              GoRoute(
                path: 'two-factor',
                builder: (_, state) => TwoFactorSetupScreen(
                  adminRequired: state.uri.queryParameters['admin'] == '1',
                ),
              ),
            ],
          ),
          GoRoute(path: 'privacy', builder: (_, _) => const PrivacyScreen()),
          GoRoute(
            path: 'delete',
            builder: (_, _) => const DeleteAccountScreen(),
          ),
        ],
      ),
      GoRoute(
        path: Routes.suggest,
        builder: (_, _) => const SuggestPointScreen(),
      ),
      GoRoute(
        path: Routes.suggestions,
        builder: (_, _) => const MySuggestionsScreen(),
        routes: [
          GoRoute(
            path: ':uuid',
            builder: (_, state) =>
                SuggestionDetailScreen(uuid: state.pathParameters['uuid']!),
          ),
        ],
      ),
      adminRoute,
    ],
  );
});

class _Splash extends StatelessWidget {
  const _Splash();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.eco.bg,
      body: const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            EcoLogo(size: 140),
            SizedBox(height: 24),
            SizedBox(
              width: 32,
              height: 32,
              child: CircularProgressIndicator(strokeWidth: 3),
            ),
          ],
        ),
      ),
    );
  }
}
