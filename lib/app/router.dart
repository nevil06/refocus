import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/app_selection/screens/app_selection_screen.dart';
import '../features/focus/screens/focus_timer_screen.dart';
import '../features/focus/screens/session_complete_screen.dart';
import '../features/home/screens/home_shell.dart';
import '../features/onboarding/providers/onboarding_provider.dart';
import '../features/onboarding/screens/name_setup_screen.dart';
import '../features/onboarding/screens/permission_setup_screen.dart';
import '../features/onboarding/screens/welcome_screen.dart';
import '../features/videos/videos_screen.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final hasCompletedOnboarding = ref.watch(onboardingCompletedProvider);

  return GoRouter(
    initialLocation: hasCompletedOnboarding ? '/home' : '/onboarding',
    routes: [
      GoRoute(
        path: '/onboarding',
        builder: (_, _) => const WelcomeScreen(),
        routes: [
          GoRoute(path: 'name', builder: (_, _) => const NameSetupScreen()),
          GoRoute(path: 'permissions', builder: (_, _) => const PermissionSetupScreen()),
        ],
      ),
      GoRoute(path: '/home', builder: (_, _) => const HomeShell()),
      GoRoute(path: '/permissions', builder: (_, _) => const PermissionSetupScreen()),
      GoRoute(path: '/apps', builder: (_, _) => const AppSelectionScreen()),
      GoRoute(path: '/focus/active', builder: (_, _) => const FocusTimerScreen()),
      GoRoute(path: '/focus/complete', builder: (_, _) => const SessionCompleteScreen()),
      GoRoute(
        path: '/videos',
        builder: (_, _) => Scaffold(appBar: AppBar(), body: const VideosScreen()),
      ),
    ],
  );
});
