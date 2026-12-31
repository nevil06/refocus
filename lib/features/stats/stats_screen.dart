import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../app/theme.dart';
import '../../core/models/focus_session.dart';
import '../../core/providers/core_providers.dart';
import '../../core/utils/time_utils.dart';
import '../../core/widgets/refocus_components.dart';
import 'stats.dart';

class StatsScreen extends ConsumerWidget {
  const StatsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final goal = ref.watch(dailyGoalProvider);
    return SafeArea(
      child: ref.watch(statsProvider).when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, _) => const Padding(
              padding: EdgeInsets.all(20),
              child: EmptyMessage(title: "Your stats didn't load", message: 'Close Refocus and open it again.'),
            ),
            data: (stats) => _content(context, stats, goal),
          ),
    );
  }

  Widget _content(BuildContext context, FocusStats stats, int goal) {
    final rows = <Widget>[];
    String? lastDay;
    for (final session in stats.sessions) {
      final day = TimeUtils.formatDateHeader(session.startTime);
      if (day != lastDay) {
        rows.add(Padding(
          padding: const EdgeInsets.only(top: 16, bottom: 4),
          child: Text(day, style: context.text.bodySmall),
        ));
        lastDay = day;
      }
      rows.add(_SessionRow(session));
    }

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
          sliver: SliverList.list(children: [
            Text('This week', style: context.text.bodyLarge!.copyWith(color: context.colors.muted)),
            const SizedBox(height: 4),
            Text(TimeUtils.formatDurationMinutes(stats.weekMinutes), style: context.text.headlineLarge),
            const SizedBox(height: 20),
            WeekChart(week: stats.week, goalMinutes: goal),
            const SizedBox(height: 24),
            RowGroup(children: [
              _Fact('Streak', stats.streakDays == 1 ? '1 day' : '${stats.streakDays} days'),
              _Fact(
                'Finished, last 30 days',
                stats.started == 0 ? 'None yet' : '${stats.finished} of ${stats.started}',
              ),
              _Fact('Blocked opens this week', '${stats.blockedOpensThisWeek}'),
              if (stats.bestHour != null) _Fact('You focus most around', _hours(stats.bestHour!)),
            ]),
            const SectionTitle('Sessions'),
            if (stats.sessions.isEmpty)
              const EmptyMessage(
                title: 'No sessions yet',
                message: 'Finish a focus session and it shows up here.',
              ),
          ]),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
          sliver: SliverList.builder(itemCount: rows.length, itemBuilder: (_, i) => rows[i]),
        ),
      ],
    );
  }

  String _hours(int hour) {
    final format = DateFormat('h a');
    return '${format.format(DateTime(2000, 1, 1, hour))} to ${format.format(DateTime(2000, 1, 1, hour + 2))}';
  }
}

class _Fact extends StatelessWidget {
  final String label;
  final String value;
  const _Fact(this.label, this.value);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Expanded(child: Text(label, style: context.text.bodyLarge!.copyWith(color: context.colors.muted))),
            const SizedBox(width: 12),
            Text(value, style: context.text.titleMedium),
          ],
        ),
      );
}

class _SessionRow extends StatelessWidget {
  final FocusSessionModel session;
  const _SessionRow(this.session);

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final completed = session.status == SessionStatus.completed;
    final minutes = completed
        ? (session.focusedSeconds / 60).round()
        : (session.completedAt?.difference(session.startTime).inMinutes ?? 0);
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    session.label?.isNotEmpty == true ? session.label! : 'Focus session',
                    style: context.text.titleMedium,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    '${TimeUtils.formatTime(session.startTime)}, ${completed ? 'finished' : 'ended early'}',
                    style: context.text.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Text(
              TimeUtils.formatDurationMinutes(minutes),
              style: context.text.titleMedium!.copyWith(color: completed ? c.ink : c.muted),
            ),
          ],
        ),
      ),
    );
  }
}

/// Focus minutes for the last seven days, with a line at the daily goal.
class WeekChart extends StatelessWidget {
  final List<DayFocus> week;
  final int goalMinutes;
  const WeekChart({super.key, required this.week, required this.goalMinutes});

  static const _height = 140.0;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final highest = week.fold(goalMinutes, (m, d) => math.max(m, d.minutes)) * 1.1;
    final summary = week
        .map((d) => '${DateFormat('EEEE').format(d.day)} ${TimeUtils.formatDurationMinutes(d.minutes)}')
        .join(', ');

    return Semantics(
      label: 'Focus per day: $summary. Daily goal ${TimeUtils.formatDurationMinutes(goalMinutes)}.',
      excludeSemantics: true,
      child: Column(
        children: [
          SizedBox(
            height: _height + 20,
            child: Stack(
              children: [
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: _height * goalMinutes / highest,
                  child: Row(
                    children: [
                      Expanded(child: Container(height: 1, color: c.muted)),
                      const SizedBox(width: 8),
                      Text('Goal ${TimeUtils.formatDurationMinutes(goalMinutes)}', style: context.text.bodySmall),
                    ],
                  ),
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (final (i, day) in week.indexed)
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            if (day.minutes > 0)
                              FittedBox(
                                child: Container(
                                  color: c.background,
                                  child: Text(
                                    TimeUtils.formatDurationMinutes(day.minutes),
                                    style: context.text.labelMedium,
                                  ),
                                ),
                              ),
                            const SizedBox(height: 4),
                            Container(
                              margin: const EdgeInsets.symmetric(horizontal: 6),
                              height: math.max(3, (_height - 8) * day.minutes / highest),
                              decoration: BoxDecoration(
                                color: day.minutes == 0
                                    ? c.line
                                    : (i == week.length - 1 ? c.sand : c.sand.withValues(alpha: 0.55)),
                                borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                              ),
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(width: 72),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              for (final (i, day) in week.indexed)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        DateFormat('E').format(day.day),
                        style: context.text.labelMedium!.copyWith(color: i == week.length - 1 ? c.ink : c.muted),
                      ),
                    ),
                  ),
                ),
              const SizedBox(width: 72),
            ],
          ),
        ],
      ),
    );
  }
}
