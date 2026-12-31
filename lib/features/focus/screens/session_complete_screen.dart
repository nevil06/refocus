import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/theme.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/utils/time_utils.dart';
import '../../../core/widgets/refocus_components.dart';
import '../../home/screens/home_shell.dart';
import '../../onboarding/providers/onboarding_provider.dart';
import '../../stats/stats.dart';
import '../providers/focus_session_provider.dart';

class SessionCompleteScreen extends ConsumerWidget {
  const SessionCompleteScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final session = ref.watch(focusSessionProvider).lastCompletedSession;
    final stats = ref.watch(statsProvider).valueOrNull;
    final goal = ref.watch(dailyGoalProvider);
    final name = ref.watch(userNameProvider);
    final focused = TimeUtils.formatDurationMinutes(((session?.focusedSeconds ?? 0) / 60).round());
    final blocked = session?.blockedAttempts ?? 0;
    final unprotectedMinutes = ((session?.unprotectedSeconds ?? 0) / 60).round();
    final onSand = context.text.bodyLarge!.copyWith(color: c.onSand);

    return Scaffold(
      backgroundColor: c.sand,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    child: SizedBox(
                      width: double.infinity,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name.isEmpty ? 'You stayed with it for' : '$name, you stayed with it for',
                            style: context.text.titleLarge!.copyWith(color: c.onSand),
                          ),
                          FittedBox(
                            child: Text(focused, style: context.text.displayLarge!.copyWith(color: c.onSand)),
                          ),
                          const SizedBox(height: 20),
                          if (session?.label?.isNotEmpty == true) Text(session!.label!, style: onSand),
                          Text(
                            blocked == 0
                                ? 'You never opened a blocked app.'
                                : 'You opened a blocked app $blocked ${blocked == 1 ? 'time' : 'times'} and came back.',
                            style: onSand,
                          ),
                          if (unprotectedMinutes > 0)
                            Text(
                              'Blocking was off for ${TimeUtils.formatDurationMinutes(unprotectedMinutes)}, which is left out.',
                              style: onSand,
                            ),
                          if (stats != null)
                            Text(
                              'Today: ${TimeUtils.formatDurationMinutes(stats.todayMinutes)} of your '
                              '${TimeUtils.formatDurationMinutes(goal)} goal.',
                              style: onSand,
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              RefocusButton(text: 'Done', onPressed: () => context.go('/home')),
              const SizedBox(height: 10),
              RefocusButton(
                text: 'See my week',
                variant: RefocusButtonVariant.quiet,
                onPressed: () {
                  ref.read(homeTabProvider.notifier).state = HomeTab.stats;
                  context.go('/home');
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
