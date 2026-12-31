import 'native_bridge_service.dart';

class PermissionStatusState {
  final bool isUsageAccessGranted;
  final bool canShowBlockScreen;
  final bool isBatteryOptimizationIgnored;
  final bool isNotificationGranted;
  final bool isNotificationListenerGranted;
  final bool isScreenPinningEnabled;

  const PermissionStatusState({
    required this.isUsageAccessGranted,
    this.canShowBlockScreen = false,
    required this.isBatteryOptimizationIgnored,
    required this.isNotificationGranted,
    this.isNotificationListenerGranted = false,
    this.isScreenPinningEnabled = true,
  });

  /// Usage Access is enough to block: without [canShowBlockScreen] the user gets a
  /// notification instead of the full block screen.
  bool get isCorePermissionGranted => isUsageAccessGranted;
}

class PermissionService {
  final NativeBridgeService _nativeBridge;

  PermissionService(this._nativeBridge);

  Future<PermissionStatusState> checkAllPermissions() async {
    final usageAccess = await _nativeBridge.hasUsageStatsPermission();
    final blockScreen = await _nativeBridge.canShowBlockScreen();
    final battery = await _nativeBridge.isIgnoringBatteryOptimizations();
    final notification = await _nativeBridge.hasNotificationPermission();
    final notificationListener = await _nativeBridge.getNotificationPermissionStatus();
    final screenPinning = await _nativeBridge.isScreenPinningEnabled();

    return PermissionStatusState(
      isUsageAccessGranted: usageAccess,
      canShowBlockScreen: blockScreen,
      isBatteryOptimizationIgnored: battery,
      isNotificationGranted: notification,
      isNotificationListenerGranted: notificationListener,
      isScreenPinningEnabled: screenPinning,
    );
  }

  Future<void> requestUsageAccess() async {
    await _nativeBridge.openUsageStatsSettings();
  }

  Future<void> requestBlockScreen() async {
    await _nativeBridge.openBlockScreenSettings();
  }

  Future<void> requestNotificationPermission() async {
    await _nativeBridge.requestNotificationPermission();
  }

  Future<void> requestBatteryOptimization() async {
    await _nativeBridge.requestBatteryOptimizationExemption();
  }

  Future<void> requestNotificationAccess() async {
    await _nativeBridge.requestNotificationAccess();
  }

  Future<void> openScreenPinningSettings() async {
    await _nativeBridge.openScreenPinningSettings();
  }
}
