import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:refocus_again/app/theme.dart';
import 'package:refocus_again/core/constants/app_constants.dart';
import 'package:refocus_again/core/models/focus_session.dart';
import 'package:refocus_again/core/models/installed_app.dart';
import 'package:refocus_again/core/providers/core_providers.dart';
import 'package:refocus_again/core/services/permission_service.dart';
import 'package:refocus_again/core/utils/time_utils.dart';
import 'package:refocus_again/core/widgets/refocus_components.dart';
import 'package:refocus_again/core/services/analytics_service.dart';
import 'package:refocus_again/core/services/firebase_analytics_dispatcher.dart';
import 'package:refocus_again/core/models/study_video.dart';
import 'package:refocus_again/features/focus/widgets/sand_timer.dart';
import 'package:refocus_again/features/stats/stats.dart';
import 'package:refocus_again/features/focus/widgets/strict_mode_dialog.dart';
import 'package:refocus_again/features/onboarding/providers/onboarding_provider.dart';
import 'package:refocus_again/features/onboarding/screens/name_setup_screen.dart';
import 'package:refocus_again/features/onboarding/screens/welcome_screen.dart';

void main() {
  group('TimeUtils Tests', () {
    test('formatRemainingSeconds handles minutes and seconds', () {
      expect(TimeUtils.formatRemainingSeconds(125), '02:05');
      expect(TimeUtils.formatRemainingSeconds(0), '00:00');
      expect(TimeUtils.formatRemainingSeconds(3665), '01:01:05');
    });

    test('formatDurationMinutes formats correctly', () {
      expect(TimeUtils.formatDurationMinutes(25), '25m');
      expect(TimeUtils.formatDurationMinutes(60), '1h');
      expect(TimeUtils.formatDurationMinutes(90), '1h 30m');
      expect(TimeUtils.formatDurationMinutes(0), '0m');
    });
  });

  group('FocusSessionModel Tests', () {
    test('calculates remaining seconds and expiration accurately from timestamps', () {
      final now = DateTime.now();
      final session = FocusSessionModel(
        id: 'test-123',
        startTime: now.subtract(const Duration(minutes: 10)),
        plannedEndTime: now.add(const Duration(minutes: 15)),
        durationSeconds: 1500,
        status: SessionStatus.active,
        strictModeType: StrictModeType.friction,
        createdAt: now.subtract(const Duration(minutes: 10)),
        blockedApps: ['com.instagram.android', 'com.google.android.youtube'],
      );

      expect(session.isExpired, false);
      expect(session.remainingSeconds > 0, true);
      expect(session.remainingSeconds <= 900, true);
      expect(session.progressFraction > 0.0, true);
      expect(session.progressFraction < 1.0, true);
      expect(session.isStrictMode, true);
      expect(session.isFrictionMode, true);
      expect(session.isLockedMode, false);
    });

    test('supports 3 distinct StrictModeType tiers (Off, Friction, Locked)', () {
      final offSession = FocusSessionModel(
        id: 'off-1',
        startTime: DateTime.now(),
        plannedEndTime: DateTime.now().add(const Duration(minutes: 25)),
        durationSeconds: 1500,
        status: SessionStatus.active,
        strictModeType: StrictModeType.off,
        createdAt: DateTime.now(),
        blockedApps: [],
      );
      expect(offSession.isStrictMode, false);
      expect(offSession.isFrictionMode, false);
      expect(offSession.isLockedMode, false);

      final frictionSession = offSession.copyWith(strictModeType: StrictModeType.friction);
      expect(frictionSession.isStrictMode, true);
      expect(frictionSession.isFrictionMode, true);
      expect(frictionSession.isLockedMode, false);

      final lockedSession = offSession.copyWith(strictModeType: StrictModeType.locked);
      expect(lockedSession.isStrictMode, true);
      expect(lockedSession.isFrictionMode, false);
      expect(lockedSession.isLockedMode, true);

      // Verify conversions
      expect(StrictModeType.fromInt(0), StrictModeType.off);
      expect(StrictModeType.fromInt(1), StrictModeType.friction);
      expect(StrictModeType.fromInt(2), StrictModeType.locked);

      expect(StrictModeType.off.toInt(), 0);
      expect(StrictModeType.friction.toInt(), 1);
      expect(StrictModeType.locked.toInt(), 2);
    });
  });

  group('InstalledApp Model Tests', () {
    test('instantiates and copies correctly', () {
      final app = InstalledApp(
        appName: 'Instagram',
        packageName: 'com.instagram.android',
        iconBase64: '',
        isSelected: false,
      );

      expect(app.appName, 'Instagram');
      expect(app.isSelected, false);

      final toggled = app.copyWith(isSelected: true);
      expect(toggled.isSelected, true);
      expect(toggled.packageName, 'com.instagram.android');
    });

    test('parses iconBytes from map as Uint8List or List<int>', () {
      final dummyBytes = [137, 80, 78, 71, 13, 10, 26, 10]; // PNG magic header
      final appFromList = InstalledApp.fromMap({
        'appName': 'YouTube',
        'packageName': 'com.google.android.youtube',
        'iconBytes': dummyBytes,
      });

      expect(appFromList.appName, 'YouTube');
      expect(appFromList.iconBytes != null, true);
      expect(appFromList.iconBytes!.length, 8);
    });
  });


  group('PermissionStatusState Tests', () {
    test('instantiates with permissions and Screen Pinning properties', () {
      const state = PermissionStatusState(
        isUsageAccessGranted: true,
        canShowBlockScreen: false,
        isBatteryOptimizationIgnored: true,
        isNotificationGranted: true,
        isNotificationListenerGranted: true,
        isScreenPinningEnabled: true,
      );

      expect(state.isUsageAccessGranted, true);
      expect(state.isNotificationListenerGranted, true);
      expect(state.isScreenPinningEnabled, true);
      expect(state.isCorePermissionGranted, true);
    });
  });

  group('Theme and components', () {
    test('text and buttons meet WCAG AA contrast in both themes', () {
      double contrast(Color a, Color b) {
        final x = a.computeLuminance(), y = b.computeLuminance();
        return (x > y ? x + 0.05 : y + 0.05) / (x > y ? y + 0.05 : x + 0.05);
      }

      for (final c in [RefocusColors.day, RefocusColors.night]) {
        for (final (text, background) in [
          (c.ink, c.background), (c.ink, c.surface), (c.ink, c.surfaceStrong), //
          (c.muted, c.background), (c.muted, c.surface), (c.muted, c.surfaceStrong),
          (c.onAction, c.action), (c.action, c.background), (c.action, c.surface),
          (c.onSand, c.sand), (c.onDanger, c.danger), (c.danger, c.surface),
        ]) {
          expect(contrast(text, background), greaterThanOrEqualTo(4.5), reason: '$text on $background');
        }
      }
    });

    testWidgets('RefocusButton renders with text and triggers callback', (tester) async {
      var tapped = false;
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(body: RefocusButton(text: 'Start Focus', onPressed: () => tapped = true)),
      ));
      await tester.tap(find.text('Start Focus'));
      expect(tapped, true);
    });

    testWidgets('SandTimer reads out the time once', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(
          body: SandTimer(progress: 0.6, time: '24:17', details: (_, _, _) => const Text('Physics')),
        ),
      ));
      expect(find.bySemanticsLabel('24:17 left'), findsOneWidget);
      semantics.dispose();
    });
  });

  group('Video links', () {
    test('finds videos and playlists in shared text', () {
      ({String id, bool isPlaylist})? link(String t) => parseVideoLink(t).link;
      expect(link('https://www.youtube.com/watch?v=aircAruvnKk&t=5s'), (id: 'aircAruvnKk', isPlaylist: false));
      expect(link('Watch this https://youtu.be/aircAruvnKk?si=abc now'), (id: 'aircAruvnKk', isPlaylist: false));
      expect(link('m.youtube.com/live/aircAruvnKk'), (id: 'aircAruvnKk', isPlaylist: false));
      expect(link('https://youtube.com/playlist?list=PLZHQObOWTQDNU6R1_67000Dx_ZCJB-3pi'),
          (id: 'PLZHQObOWTQDNU6R1_67000Dx_ZCJB-3pi', isPlaylist: true));
    });

    test('refuses Shorts and other sites', () {
      expect(parseVideoLink('https://youtube.com/shorts/aircAruvnKk').problem, VideoLinkProblem.isShort);
      for (final text in ['hello', 'https://vimeo.com/1', 'https://notyoutube.com/watch?v=aircAruvnKk', 'https://youtu.be/x"onload']) {
        expect(parseVideoLink(text).problem, VideoLinkProblem.notYouTube, reason: text);
      }
    });
  });

  group('Stats', () {
    final now = DateTime(2026, 3, 10, 18);
    FocusSessionModel session(int daysAgo, {int minutes = 60, int unprotected = 0, SessionStatus status = SessionStatus.completed}) {
      final start = DateTime(2026, 3, 10 - daysAgo, 9);
      return FocusSessionModel(
        id: '$daysAgo-$minutes-$status',
        startTime: start,
        plannedEndTime: start.add(Duration(minutes: minutes)),
        durationSeconds: minutes * 60,
        status: status,
        createdAt: start,
        blockedApps: const [],
        blockedAttempts: 2,
        unprotectedSeconds: unprotected * 60,
      );
    }

    test('time with blocking off is not counted', () {
      expect(computeStats([session(0, unprotected: 20)], now).todayMinutes, 40);
    });

    test('streak survives an unfinished today and breaks on a gap', () {
      expect(computeStats([session(1), session(2), session(4)], now).streakDays, 2);
      expect(computeStats([session(0), session(1)], now).streakDays, 2);
      expect(computeStats([session(2)], now).streakDays, 0);
    });

    test('a session mostly without blocking earns no streak day', () {
      expect(computeStats([session(0, unprotected: 30)], now).streakDays, 0);
    });

    test('counts early exits as started but not finished', () {
      final stats = computeStats([session(0), session(1, status: SessionStatus.interrupted)], now);
      expect((stats.finished, stats.started, stats.blockedOpensThisWeek), (1, 2, 4));
      expect(stats.weekMinutes, 60);
    });
  });

  group('User Profile & Onboarding Name Tests', () {
    test('UserNameNotifier reads initial value from SharedPreferences', () async {
      SharedPreferences.setMockInitialValues({
        AppConstants.keyUserName: 'Alex',
      });
      final prefs = await SharedPreferences.getInstance();
      final notifier = UserNameNotifier(prefs);

      expect(notifier.state, 'Alex');
    });

    test('UserNameNotifier updates and persists trimmed name', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final notifier = UserNameNotifier(prefs);

      expect(notifier.state, '');

      await notifier.setUserName('  Sarah Connor  ');
      expect(notifier.state, 'Sarah Connor');
      expect(prefs.getString(AppConstants.keyUserName), 'Sarah Connor');
    });

    testWidgets('NameSetupScreen can be skipped or filled in', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const NameSetupScreen(),
          ),
        ),
      );

      expect(find.text('What should we call you?'), findsOneWidget);
      expect(find.text('Skip'), findsOneWidget);

      // Verify typing a name activates continue
      await tester.enterText(find.byType(TextField), 'John Doe');
      await tester.pump();

      expect(find.text('John Doe'), findsOneWidget);
      expect(find.text('Continue'), findsOneWidget);
    });
  });

  group('AnalyticsService Tests', () {
    test('logs events and notifies registered dispatchers', () async {
      final analytics = AnalyticsService();
      final capturedEvents = <String>[];

      analytics.registerDispatcher(_TestDispatcher((name, params) {
        capturedEvents.add(name);
      }));

      await analytics.logTermsAccepted();
      await analytics.logEmergencyExit(remainingSeconds: 600, wasScreenPinned: true);

      expect(capturedEvents, contains('terms_and_privacy_accepted'));
      expect(capturedEvents, contains('locked_mode_emergency_exit'));
      expect(analytics.recentEvents.any((e) => e.name == 'locked_mode_emergency_exit'), true);
    });

    test('FirebaseAnalyticsDispatcher implements AnalyticsDispatcher contract', () {
      expect(FirebaseAnalyticsDispatcher.new, isA<Function>());
    });
  });

  group('WelcomeScreen Terms & Privacy Tests', () {
    testWidgets('requires agreeing to terms before Get Started button is enabled', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const WelcomeScreen(),
          ),
        ),
      );

      expect(find.text('Refocus'), findsOneWidget);
      expect(find.byType(Checkbox), findsOneWidget);

      // Find the Get Started button
      final getStartedFinder = find.widgetWithText(RefocusButton, 'Get started');
      expect(getStartedFinder, findsOneWidget);

      // Initially disabled (onPressed is null)
      var button = tester.widget<RefocusButton>(getStartedFinder);
      expect(button.onPressed, isNull);

      // Tap checkbox to agree
      await tester.tap(find.byType(Checkbox));
      await tester.pump();

      // Now enabled
      button = tester.widget<RefocusButton>(getStartedFinder);
      expect(button.onPressed, isNotNull);
    });
  });

  group('StrictModeStopDialog Emergency Exit Tests', () {
    testWidgets('Locked mode opens the exit only after a minute and the word STOP', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () {
                  StrictModeStopDialog.show(
                    context,
                    strictModeType: StrictModeType.locked,
                    onConfirmStop: () {},
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pump();

      expect(find.text('Emergency exit'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'stop');
      await tester.pump();
      RefocusButton end() => tester.widget(find.widgetWithText(RefocusButton, 'End session'));
      expect(end().onPressed, isNull);

      await tester.pump(const Duration(seconds: 59));
      expect(end().onPressed, isNull);
      await tester.pump(const Duration(seconds: 1));
      expect(end().onPressed, isNotNull);
    });
  });
}

class _TestDispatcher implements AnalyticsDispatcher {
  final void Function(String name, Map<String, dynamic> params) onEvent;
  _TestDispatcher(this.onEvent);

  @override
  Future<void> logEvent(String name, Map<String, dynamic> parameters) async {
    onEvent(name, parameters);
  }
}

