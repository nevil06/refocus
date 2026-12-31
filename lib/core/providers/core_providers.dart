import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../constants/app_constants.dart';
import '../database/app_database.dart';
import '../services/analytics_service.dart';
import '../services/native_bridge_service.dart';
import '../services/permission_service.dart';

final analyticsServiceProvider = Provider<AnalyticsService>((ref) {
  return AnalyticsService();
});

final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError('Initialize in main()');
});

final databaseProvider = Provider<AppDatabase>((ref) {
  return AppDatabase.instance;
});

final nativeBridgeProvider = Provider<NativeBridgeService>((ref) {
  return NativeBridgeService();
});

final permissionServiceProvider = Provider<PermissionService>((ref) {
  final bridge = ref.watch(nativeBridgeProvider);
  return PermissionService(bridge);
});

final permissionStatusProvider = FutureProvider.autoDispose<PermissionStatusState>((ref) async {
  final service = ref.watch(permissionServiceProvider);
  return await service.checkAllPermissions();
});

final appVersionProvider = FutureProvider<String>((ref) => ref.watch(nativeBridgeProvider).getAppVersion());

/// A preference that is saved as soon as it changes.
class PreferenceNotifier<T extends Object> extends StateNotifier<T> {
  final SharedPreferences _prefs;
  final String _key;
  PreferenceNotifier(this._prefs, this._key, T fallback) : super(_prefs.get(_key) as T? ?? fallback);

  Future<void> set(T value) async {
    state = value;
    await switch (value) {
      final int v => _prefs.setInt(_key, v),
      final bool v => _prefs.setBool(_key, v),
      _ => _prefs.setString(_key, value.toString()),
    };
  }
}

final dailyGoalProvider = StateNotifierProvider<PreferenceNotifier<int>, int>(
  (ref) => PreferenceNotifier(ref.watch(sharedPreferencesProvider), AppConstants.keyDailyGoalMinutes, 60),
);
final lastDurationProvider = StateNotifierProvider<PreferenceNotifier<int>, int>(
  (ref) => PreferenceNotifier(ref.watch(sharedPreferencesProvider), AppConstants.keyDefaultDurationMinutes, 25),
);
final lastModeProvider = StateNotifierProvider<PreferenceNotifier<int>, int>(
  (ref) => PreferenceNotifier(ref.watch(sharedPreferencesProvider), AppConstants.keyDefaultStrictMode, 1),
);
final pinScreenProvider = StateNotifierProvider<PreferenceNotifier<bool>, bool>(
  (ref) => PreferenceNotifier(ref.watch(sharedPreferencesProvider), AppConstants.keyPinScreen, false),
);
final themeModeProvider = StateNotifierProvider<PreferenceNotifier<String>, String>(
  (ref) => PreferenceNotifier(ref.watch(sharedPreferencesProvider), AppConstants.keyThemeMode, 'system'),
);

final notificationBlockingEnabledProvider = StateNotifierProvider<NotificationBlockingNotifier, bool>((ref) {
  final bridge = ref.watch(nativeBridgeProvider);
  return NotificationBlockingNotifier(bridge);
});

class NotificationBlockingNotifier extends StateNotifier<bool> {
  final NativeBridgeService _bridge;

  NotificationBlockingNotifier(this._bridge) : super(true) {
    _load();
  }

  Future<void> _load() async {
    final enabled = await _bridge.isNotificationBlockingEnabled();
    state = enabled;
  }

  Future<void> toggle(bool enabled) async {
    state = enabled;
    await _bridge.setNotificationBlockingEnabled(enabled);
  }
}
