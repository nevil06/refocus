import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/router.dart';
import 'app/theme.dart';
import 'core/database/app_database.dart';
import 'core/models/focus_session.dart';
import 'core/providers/core_providers.dart';
import 'core/services/analytics_service.dart';
import 'core/services/firebase_analytics_dispatcher.dart';
import 'package:firebase_core/firebase_core.dart';
import 'features/focus/providers/focus_session_provider.dart';
import 'features/home/screens/home_shell.dart';
import 'features/onboarding/providers/onboarding_provider.dart';
import 'features/stats/stats.dart';
import 'features/videos/videos.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Firebase and register analytics dispatcher safely
  try {
    await Firebase.initializeApp();
    AnalyticsService().registerDispatcher(FirebaseAnalyticsDispatcher());
  } catch (e) {
    debugPrint('Firebase initialization skipped or failed: $e');
  }

  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(['Lexend font'], await rootBundle.loadString('assets/fonts/OFL.txt'));
  });

  final sharedPreferences = await SharedPreferences.getInstance();
  // Ensure database initialization
  await AppDatabase.instance.database;

  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(sharedPreferences),
      ],
      child: const RefocusAgainApp(),
    ),
  );
}

class RefocusAgainApp extends ConsumerStatefulWidget {
  const RefocusAgainApp({super.key});

  @override
  ConsumerState<RefocusAgainApp> createState() => _RefocusAgainAppState();
}

class _RefocusAgainAppState extends ConsumerState<RefocusAgainApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _takeSharedLink();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    // Permissions, the clock and the session can all have changed while Refocus was in the background.
    ref.invalidate(permissionStatusProvider);
    ref.invalidate(statsProvider);
    ref.read(focusSessionProvider.notifier).recoverSession();
    _takeSharedLink();
  }

  Future<void> _takeSharedLink() async {
    final text = await ref.read(nativeBridgeProvider).takeSharedText();
    if (text == null || !mounted || !ref.read(onboardingCompletedProvider)) return;
    ref.read(sharedLinkProvider.notifier).state = text;
    ref.read(homeTabProvider.notifier).state = HomeTab.videos;
    ref.read(routerProvider).go('/home');
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(routerProvider);
    ref.listen(focusSessionProvider.select((s) => s.lastCompletedSession), (_, session) {
      if (session?.status == SessionStatus.completed) router.go('/focus/complete');
    });

    return MaterialApp.router(
      title: 'Refocus',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: switch (ref.watch(themeModeProvider)) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      },
      routerConfig: router,
    );
  }
}
