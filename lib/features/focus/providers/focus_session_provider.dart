import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../../core/database/app_database.dart';
import '../../../core/models/focus_session.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/services/native_bridge_service.dart';

class FocusSessionState {
  final FocusSessionModel? activeSession;
  final FocusSessionModel? lastCompletedSession;
  final bool isLoading;
  final String? errorMessage;
  final bool isScreenPinned;

  FocusSessionState({
    this.activeSession,
    this.lastCompletedSession,
    this.isLoading = false,
    this.errorMessage,
    this.isScreenPinned = false,
  });

  bool get isSessionActive =>
      activeSession != null &&
      activeSession!.status == SessionStatus.active &&
      !activeSession!.isExpired;

  FocusSessionState copyWith({
    FocusSessionModel? activeSession,
    FocusSessionModel? lastCompletedSession,
    bool? isLoading,
    String? errorMessage,
    bool? isScreenPinned,
    bool clearActiveSession = false,
  }) {
    return FocusSessionState(
      activeSession: clearActiveSession ? null : (activeSession ?? this.activeSession),
      lastCompletedSession: lastCompletedSession ?? this.lastCompletedSession,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage,
      isScreenPinned: isScreenPinned ?? this.isScreenPinned,
    );
  }
}

final focusSessionProvider =
    StateNotifierProvider<FocusSessionNotifier, FocusSessionState>((ref) {
  final nativeBridge = ref.watch(nativeBridgeProvider);
  final database = ref.watch(databaseProvider);
  return FocusSessionNotifier(nativeBridge, database);
});

class FocusSessionNotifier extends StateNotifier<FocusSessionState> {
  final NativeBridgeService _nativeBridge;
  final AppDatabase _database;
  static const _uuid = Uuid();

  FocusSessionNotifier(this._nativeBridge, this._database)
      : super(FocusSessionState(isLoading: true)) {
    recoverSession();
  }

  /// Reads the session back from Android, which keeps the authoritative end time.
  Future<void> recoverSession() async {
    if (_isProcessing) return;
    state = state.copyWith(isLoading: true);
    try {
      final nativeSessionData = await _nativeBridge.getActiveSessionState();
      if (nativeSessionData != null) {
        final endTimeMs = nativeSessionData['endTime'] as int? ?? 0;
        final nowMs = DateTime.now().millisecondsSinceEpoch;

        if (endTimeMs > nowMs) {
          final id = nativeSessionData['id'] as String? ?? _uuid.v4();
          final startTimeMs = nativeSessionData['startTime'] as int? ?? nowMs;
          final durationSec = nativeSessionData['durationSeconds'] as int? ?? ((endTimeMs - startTimeMs) ~/ 1000);
          final rawPackages = nativeSessionData['blockedPackages'] as List<dynamic>? ?? [];
          final blockedList = rawPackages.map((e) => e.toString()).toList();
          final rawStrictType = nativeSessionData['strictModeType'] as int?;
          final isStrict = nativeSessionData['isStrict'] as bool? ?? false;
          final strictModeType = rawStrictType != null
              ? StrictModeType.fromInt(rawStrictType)
              : (isStrict ? StrictModeType.friction : StrictModeType.off);
          final label = nativeSessionData['label'] as String?;

          final session = FocusSessionModel(
            id: id,
            startTime: DateTime.fromMillisecondsSinceEpoch(startTimeMs),
            plannedEndTime: DateTime.fromMillisecondsSinceEpoch(endTimeMs),
            durationSeconds: durationSec,
            status: SessionStatus.active,
            strictModeType: strictModeType,
            createdAt: DateTime.fromMillisecondsSinceEpoch(startTimeMs),
            blockedApps: blockedList,
            label: label,
          );

          await _database.insertSession(session);
          final inLock = await _nativeBridge.isInLockTaskMode();
          state = state.copyWith(activeSession: session, isLoading: false, isScreenPinned: inLock);
          return;
        } else {
          // Clean up expired session
          await _nativeBridge.stopBlocking();
          await _nativeBridge.stopScreenPinning();
        }
      }

      // Check database for active session
      final dbActiveSession = await _database.getActiveSession();
      if (dbActiveSession != null) {
        if (!dbActiveSession.isExpired) {
          // Android no longer has this session, so nothing is blocked. Don't show it as running.
          await _database.updateSessionStatus(dbActiveSession.id, SessionStatus.interrupted);
        } else {
          final stats = await _nativeBridge.getSessionStats();
          await _database.updateSessionStatus(
            dbActiveSession.id,
            SessionStatus.completed,
            completedAt: dbActiveSession.plannedEndTime,
            blockedAttempts: stats.blockedAttempts,
            unprotectedSeconds: stats.unprotectedSeconds,
          );
          await _nativeBridge.stopScreenPinning();
          state = state.copyWith(
            isLoading: false,
            clearActiveSession: true,
            isScreenPinned: false,
            lastCompletedSession: dbActiveSession.copyWith(
              status: SessionStatus.completed,
              completedAt: dbActiveSession.plannedEndTime,
              blockedAttempts: stats.blockedAttempts,
              unprotectedSeconds: stats.unprotectedSeconds,
            ),
          );
          return;
        }
      }

      await _nativeBridge.stopScreenPinning();
      state = state.copyWith(isLoading: false, clearActiveSession: true, isScreenPinned: false);
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
    }
  }

  Future<bool> startFocusSession({
    required int durationMinutes,
    required List<String> blockedPackages,
    bool? isStrictMode,
    StrictModeType? strictModeType,
    String? label,
    bool isScreenPinning = false,
  }) async {
    if (state.isSessionActive || _isProcessing) return false;
    _isProcessing = true;
    state = state.copyWith(isLoading: true, errorMessage: null);

    final resolvedStrictMode = strictModeType ??
        (isStrictMode == true ? StrictModeType.friction : StrictModeType.off);

    final sessionId = _uuid.v4();
    final now = DateTime.now();
    final durationSeconds = durationMinutes * 60;
    final plannedEndTime = now.add(Duration(seconds: durationSeconds));

    final session = FocusSessionModel(
      id: sessionId,
      startTime: now,
      plannedEndTime: plannedEndTime,
      durationSeconds: durationSeconds,
      status: SessionStatus.active,
      strictModeType: resolvedStrictMode,
      createdAt: now,
      blockedApps: blockedPackages,
      label: label,
    );

    try {
      // 1. Persist to local SQLite DB
      await _database.insertSession(session);

      // 2. Start Kotlin native foreground service that blocks apps
      final nativeStarted = await _nativeBridge.startBlocking(
        sessionId: sessionId,
        startTime: now,
        plannedEndTime: plannedEndTime,
        durationSeconds: durationSeconds,
        blockedPackages: blockedPackages,
        isStrict: resolvedStrictMode != StrictModeType.off,
        strictModeType: resolvedStrictMode.toInt(),
        label: label,
      );

      if (!nativeStarted) {
        // Without this the saved row would come back as a running session that blocks nothing.
        await _database.updateSessionStatus(sessionId, SessionStatus.cancelled);
        throw Exception("Failed to start native blocker service.");
      }

      // 3. Optional Screen Pinning
      final pinned = isScreenPinning && await _nativeBridge.startScreenPinning();

      state = state.copyWith(
        activeSession: session,
        isLoading: false,
        isScreenPinned: pinned,
      );
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: "Error starting session: ${e.toString()}",
      );
      return false;
    } finally {
      _isProcessing = false;
    }
  }

  bool _isProcessing = false;

  Future<void> pinScreen() async {
    final pinned = await _nativeBridge.startScreenPinning();
    state = state.copyWith(isScreenPinned: pinned);
  }

  Future<void> refreshPinned() async {
    final pinned = await _nativeBridge.isInLockTaskMode();
    if (pinned != state.isScreenPinned) state = state.copyWith(isScreenPinned: pinned);
  }

  Future<void> stopSession({required bool isInterrupted}) async {
    final current = state.activeSession;
    if (current == null || _isProcessing) return;
    _isProcessing = true;

    state = state.copyWith(isLoading: true);
    try {
      final stats = await _nativeBridge.getSessionStats();
      await _nativeBridge.stopBlocking();
      await _nativeBridge.stopScreenPinning();
      final finalStatus = isInterrupted ? SessionStatus.interrupted : SessionStatus.cancelled;
      await _database.updateSessionStatus(
        current.id,
        finalStatus,
        completedAt: DateTime.now(),
        blockedAttempts: stats.blockedAttempts,
        unprotectedSeconds: stats.unprotectedSeconds,
      );
      state = state.copyWith(
        isLoading: false,
        clearActiveSession: true,
        isScreenPinned: false,
        lastCompletedSession: current.copyWith(status: finalStatus),
      );
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
    } finally {
      _isProcessing = false;
    }
  }

  Future<void> completeSession() async {
    final current = state.activeSession;
    if (current == null || _isProcessing) return;
    _isProcessing = true;

    state = state.copyWith(isLoading: true);
    try {
      // If the phone's clock was moved forward, Android has moved the end time along with it.
      final native = await _nativeBridge.getActiveSessionState();
      final endMs = native?['endTime'] as int? ?? 0;
      if (endMs - DateTime.now().millisecondsSinceEpoch > 2000) {
        state = state.copyWith(
          isLoading: false,
          activeSession: current.copyWith(
            startTime: DateTime.fromMillisecondsSinceEpoch(native!['startTime'] as int),
            plannedEndTime: DateTime.fromMillisecondsSinceEpoch(endMs),
          ),
        );
        return;
      }

      final stats = await _nativeBridge.getSessionStats();
      await _nativeBridge.stopBlocking();
      await _nativeBridge.stopScreenPinning();
      final completedSession = current.copyWith(
        status: SessionStatus.completed,
        completedAt: DateTime.now(),
        blockedAttempts: stats.blockedAttempts,
        unprotectedSeconds: stats.unprotectedSeconds,
      );
      await _database.updateSessionStatus(
        current.id,
        SessionStatus.completed,
        completedAt: completedSession.completedAt,
        blockedAttempts: stats.blockedAttempts,
        unprotectedSeconds: stats.unprotectedSeconds,
      );
      state = state.copyWith(
        isLoading: false,
        clearActiveSession: true,
        isScreenPinned: false,
        lastCompletedSession: completedSession,
      );
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
    } finally {
      _isProcessing = false;
    }
  }
}
