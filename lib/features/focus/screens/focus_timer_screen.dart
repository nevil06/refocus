import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/theme.dart';
import '../../../core/models/focus_session.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/utils/time_utils.dart';
import '../../../core/widgets/refocus_components.dart';
import '../providers/focus_session_provider.dart';
import '../providers/timer_provider.dart';
import '../widgets/sand_timer.dart';
import '../widgets/strict_mode_dialog.dart';

class FocusTimerScreen extends ConsumerWidget {
  const FocusTimerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Theme(
      data: AppTheme.dark,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: AppTheme.overlayFor(Brightness.dark),
        child: Builder(builder: (context) => _build(context, ref)),
      ),
    );
  }

  Widget _build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(focusSessionProvider);
    final session = state.activeSession;
    if (session == null) {
      return Scaffold(
        body: Center(
          child: state.isLoading
              ? const CircularProgressIndicator()
              : RefocusButton(text: 'Back to start', isFullWidth: false, onPressed: () => context.go('/home')),
        ),
      );
    }
    final timer = ref.watch(timerProvider);
    final permissions = ref.watch(permissionStatusProvider).valueOrNull;
    final isProtected = permissions?.isUsageAccessGranted ?? true;
    final wantsPin = ref.watch(pinScreenProvider);
    final service = ref.read(permissionServiceProvider);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) context.go('/home');
      },
      child: Scaffold(
        // The keyboard only opens for the exit dialog, which moves by itself.
        resizeToAvoidBottomInset: false,
        body: Stack(
          fit: StackFit.expand,
          children: [
            SandTimer(
              hasNotice: !isProtected || (wantsPin && !state.isScreenPinned),
              progress: timer.progress,
              time: TimeUtils.formatRemainingSeconds(timer.remainingSeconds),
              details: (context, ink, muted) => Column(
                children: [
                  Text(
                    session.label?.isNotEmpty == true ? session.label! : 'Focus session',
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.headlineMedium!.copyWith(color: ink),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Ends at ${TimeUtils.formatTime(session.plannedEndTime)}, '
                    '${session.blockedApps.length} ${session.blockedApps.length == 1 ? 'app' : 'apps'} blocked',
                    textAlign: TextAlign.center,
                    style: context.text.bodyLarge!.copyWith(color: muted),
                  ),
                ],
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    if (!isProtected)
                      Notice(
                        title: 'Blocking is off',
                        message: "Usage Access was turned off, so this time won't count.",
                        actionText: 'Turn it back on',
                        onAction: service.requestUsageAccess,
                      )
                    else if (wantsPin && !state.isScreenPinned)
                      Notice(
                        title: 'Screen is not pinned',
                        message: 'Your apps are still blocked.',
                        actionText: 'Pin it again',
                        onAction: ref.read(focusSessionProvider.notifier).pinScreen,
                      ),
                    const Spacer(),
                    // These sit on solid colour because the sand rises behind them.
                    RefocusButton(
                      text: 'Study videos',
                      icon: Icons.play_circle_outline_rounded,
                      variant: RefocusButtonVariant.quiet,
                      onPressed: () => context.push('/videos'),
                    ),
                    const SizedBox(height: 10),
                    RefocusButton(
                      text: session.isLockedMode ? 'Emergency exit' : 'End session',
                      variant: RefocusButtonVariant.quiet,
                      onPressed: () => _confirmStop(context, ref, session),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _confirmStop(BuildContext context, WidgetRef ref, FocusSessionModel session) {
    final analytics = ref.read(analyticsServiceProvider);
    final sessions = ref.read(focusSessionProvider.notifier);
    final router = GoRouter.of(context);
    final wasPinned = ref.read(focusSessionProvider).isScreenPinned;
    StrictModeStopDialog.show(
      context,
      strictModeType: session.strictModeType,
      onConfirmStop: () async {
        if (session.isLockedMode) {
          analytics.logEmergencyExit(remainingSeconds: session.remainingSeconds, wasScreenPinned: wasPinned);
        }
        await sessions.stopSession(isInterrupted: true);
        router.go('/home');
      },
    );
  }
}
