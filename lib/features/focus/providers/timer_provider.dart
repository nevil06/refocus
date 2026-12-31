import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/models/focus_session.dart';
import 'focus_session_provider.dart';

class TimerState {
  final int remainingSeconds;
  final double progress;
  final bool isCompleted;

  const TimerState({
    required this.remainingSeconds,
    required this.progress,
    this.isCompleted = false,
  });
}

final timerProvider = StateNotifierProvider.autoDispose<TimerNotifier, TimerState>((ref) {
  // Watch specifically the active session instance to avoid rebuilding on isLoading changes
  final activeSession = ref.watch(focusSessionProvider.select((s) => s.activeSession));
  return TimerNotifier(activeSession, ref);
});

class TimerNotifier extends StateNotifier<TimerState> {
  final FocusSessionModel? _activeSession;
  final Ref _ref;
  Timer? _timer;
  bool _hasTriggeredCompletion = false;
  DateTime _lastTick = DateTime.now();
  final _sinceLastTick = Stopwatch()..start();
  int _ticks = 0;

  TimerNotifier(this._activeSession, this._ref)
      : super(TimerState(
          remainingSeconds: _activeSession?.remainingSeconds ?? 0,
          progress: _activeSession?.progressFraction ?? 0.0,
          isCompleted: (_activeSession != null && _activeSession.remainingSeconds <= 0),
        )) {
    _startTicking();
  }

  void _startTicking() {
    _timer?.cancel();
    if (_activeSession == null) return;

    _tick(); // initial calculation
    if (!_hasTriggeredCompletion) {
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (_clockJumped()) {
          // Android moved the session's end along with the clock, so read it again before showing time.
          _ref.read(focusSessionProvider.notifier).recoverSession();
          return;
        }
        // Unpinning doesn't leave the app, so nothing else would notice it.
        final sessions = _ref.read(focusSessionProvider);
        if (++_ticks % 3 == 0 && sessions.isScreenPinned) {
          _ref.read(focusSessionProvider.notifier).refreshPinned();
        }
        _tick();
      });
    }
  }

  bool _clockJumped() {
    final now = DateTime.now();
    final drift = now.difference(_lastTick) - _sinceLastTick.elapsed;
    _lastTick = now;
    _sinceLastTick.reset();
    return drift.inSeconds.abs() > 30;
  }

  void _tick() {
    if (_activeSession == null) {
      _timer?.cancel();
      return;
    }

    final remaining = _activeSession.remainingSeconds;
    final progress = _activeSession.progressFraction;

    if (remaining <= 0) {
      _timer?.cancel();
      state = const TimerState(
        remainingSeconds: 0,
        progress: 1.0,
        isCompleted: true,
      );

      if (!_hasTriggeredCompletion) {
        _hasTriggeredCompletion = true;
        // Schedule completion on next microtask to avoid recursive re-entrant Riverpod state builds
        Future.microtask(() {
          _ref.read(focusSessionProvider.notifier).completeSession();
        });
      }
    } else {
      state = TimerState(
        remainingSeconds: remaining,
        progress: progress,
        isCompleted: false,
      );
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}

