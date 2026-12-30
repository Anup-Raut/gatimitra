import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/cognitive/cognitive_hub_screen.dart';
import '../../features/dashboard/clinician_share_screen.dart';
import '../../features/dashboard/dashboard_screen.dart';
import '../../features/dashboard/home_screen.dart';
import '../../features/dashboard/settings_screen.dart';
import '../../features/dual_task/dual_task_hub_screen.dart';
import '../../features/gait/gait_hub_screen.dart';
import '../../features/onboarding/onboarding_screen.dart';
import '../services/api_service.dart';
import '../widgets/mobile_frame.dart';

/// Application route constants.
abstract final class AppRoutes {
  static const String root = '/';
  static const String onboarding = '/onboarding';
  static const String home = '/home';
  static const String settings = '/settings';
  static const String gait = '/gait';
  static const String cognitive = '/cognitive';
  static const String dualTask = '/dual-task';
  static const String dashboard = '/dashboard';
  static const String sharePrefix = '/share/';
}

/// Calm fade + gentle vertical slide page transition respecting
/// `MediaQuery.disableAnimations`.
CustomTransitionPage<void> _calmPage({
  required GoRouterState state,
  required Widget child,
}) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    transitionDuration: const Duration(milliseconds: 260),
    reverseTransitionDuration: const Duration(milliseconds: 200),
    child: child,
    transitionsBuilder: (context, animation, secondaryAnimation, pageChild) {
      if (MediaQuery.disableAnimationsOf(context)) {
        return pageChild;
      }
      final curved = CurvedAnimation(
        parent: animation,
        curve: const Cubic(0.2, 0.0, 0.0, 1.0),
      );
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.03),
            end: Offset.zero,
          ).animate(curved),
          child: pageChild,
        ),
      );
    },
  );
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final onboardedNotifier = ValueNotifier<bool>(
    ref.read(activeSessionProvider).isOnboarded,
  );

  ref.listen<ActiveSessionState>(activeSessionProvider, (_, next) {
    if (onboardedNotifier.value != next.isOnboarded) {
      onboardedNotifier.value = next.isOnboarded;
    }
  });

  final router = GoRouter(
    initialLocation:
        onboardedNotifier.value ? AppRoutes.home : AppRoutes.onboarding,
    refreshListenable: onboardedNotifier,
    redirect: (context, state) {
      final path = state.uri.path;
      final isOnboarded = onboardedNotifier.value;

      // Public read-only clinician share link bypasses onboarding/login.
      if (path.startsWith(AppRoutes.sharePrefix)) {
        return null;
      }

      if (path == AppRoutes.root) {
        return isOnboarded ? AppRoutes.home : AppRoutes.onboarding;
      }
      if (!isOnboarded && path != AppRoutes.onboarding) {
        return AppRoutes.onboarding;
      }
      if (isOnboarded && path == AppRoutes.onboarding) {
        return AppRoutes.home;
      }
      return null;
    },
    routes: [
      ShellRoute(
        builder: (context, state, child) => MobileFrame(child: child),
        routes: [
          GoRoute(
            path: AppRoutes.onboarding,
            pageBuilder: (context, state) => _calmPage(
              state: state,
              child: const OnboardingScreen(),
            ),
          ),
          GoRoute(
            path: AppRoutes.home,
            pageBuilder: (context, state) => _calmPage(
              state: state,
              child: const HomeScreen(),
            ),
          ),
          GoRoute(
            path: AppRoutes.settings,
            pageBuilder: (context, state) => _calmPage(
              state: state,
              child: const SettingsScreen(),
            ),
          ),
          GoRoute(
            path: AppRoutes.gait,
            pageBuilder: (context, state) {
              final initialTab = state.uri.queryParameters['tab'] == 'sway' ? 1 : 0;
              return _calmPage(
                state: state,
                child: GaitHubScreen(initialMode: initialTab),
              );
            },
          ),
          GoRoute(
            path: AppRoutes.cognitive,
            pageBuilder: (context, state) => _calmPage(
              state: state,
              child: const CognitiveHubScreen(),
            ),
          ),
          GoRoute(
            path: AppRoutes.dualTask,
            pageBuilder: (context, state) => _calmPage(
              state: state,
              child: const DualTaskHubScreen(),
            ),
          ),
          GoRoute(
            path: AppRoutes.dashboard,
            pageBuilder: (context, state) => _calmPage(
              state: state,
              child: const DashboardScreen(),
            ),
          ),
          GoRoute(
            path: '/share/:token',
            pageBuilder: (context, state) => _calmPage(
              state: state,
              child: ClinicianShareScreen(
                token: state.pathParameters['token'] ?? '',
              ),
            ),
          ),
        ],
      ),
    ],
  );

  ref.onDispose(() {
    onboardedNotifier.dispose();
    router.dispose();
  });
  return router;
});
