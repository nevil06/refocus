import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/models/focus_session.dart';
import '../../core/providers/core_providers.dart';
import '../focus/providers/focus_session_provider.dart';

typedef DayFocus = ({DateTime day, int minutes});

class FocusStats {
  final int todayMinutes;
  final int streakDays;
  final List<DayFocus> week;

  /// Finished and total sessions in the last 30 days.
  final int finished;
  final int started;
  final int blockedOpensThisWeek;

  /// Start of the two-hour window with the most focus, or null when there is too little to say.
  final int? bestHour;
  final List<FocusSessionModel> sessions;

  const FocusStats({
    required this.todayMinutes,
    required this.streakDays,
    required this.week,
    required this.finished,
    required this.started,
    required this.blockedOpensThisWeek,
    required this.bestHour,
    required this.sessions,
  });

  int get weekMinutes => week.fold(0, (sum, d) => sum + d.minutes);
}

DateTime _dayOf(DateTime t, [int offset = 0]) => DateTime(t.year, t.month, t.day + offset);

FocusStats computeStats(List<FocusSessionModel> all, DateTime now) {
  final sessions = all.where((s) => s.status != SessionStatus.active).toList();
  final done = sessions.where((s) => s.status == SessionStatus.completed).toList();

  final secondsByDay = <DateTime, int>{};
  final secondsByHour = List.filled(24, 0);
  for (final s in done) {
    secondsByDay.update(_dayOf(s.startTime), (v) => v + s.focusedSeconds, ifAbsent: () => s.focusedSeconds);
    secondsByHour[s.startTime.hour] += s.focusedSeconds;
  }
  final week = [
    for (var i = 6; i >= 0; i--) (day: _dayOf(now, -i), minutes: ((secondsByDay[_dayOf(now, -i)] ?? 0) / 60).round()),
  ];

  // Today does not break a streak until the day is over.
  final streakDays = {for (final s in done.where((s) => s.countsForStreak)) _dayOf(s.startTime)};
  var offset = streakDays.contains(_dayOf(now)) ? 0 : -1;
  var streak = 0;
  while (streakDays.contains(_dayOf(now, offset))) {
    streak++;
    offset--;
  }

  int? bestHour;
  if (done.length >= 5) {
    var best = -1;
    for (var h = 0; h < 24; h++) {
      final total = secondsByHour[h] + secondsByHour[(h + 1) % 24];
      if (total > best) {
        best = total;
        bestHour = h;
      }
    }
  }

  final monthAgo = _dayOf(now, -29);
  final weekAgo = _dayOf(now, -6);
  final month = sessions.where((s) => !s.startTime.isBefore(monthAgo));
  return FocusStats(
    todayMinutes: week.last.minutes,
    streakDays: streak,
    week: week,
    finished: month.where((s) => s.status == SessionStatus.completed).length,
    started: month.where((s) => s.status != SessionStatus.cancelled).length,
    blockedOpensThisWeek:
        sessions.where((s) => !s.startTime.isBefore(weekAgo)).fold(0, (sum, s) => sum + s.blockedAttempts),
    bestHour: bestHour,
    sessions: sessions,
  );
}

final statsProvider = FutureProvider.autoDispose<FocusStats>((ref) async {
  ref.watch(focusSessionProvider.select((s) => (s.activeSession?.id, s.lastCompletedSession)));
  return computeStats(await ref.watch(databaseProvider).getAllSessions(), DateTime.now());
});
