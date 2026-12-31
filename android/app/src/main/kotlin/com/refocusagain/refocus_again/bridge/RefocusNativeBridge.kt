package com.refocusagain.refocus_again.bridge

import android.app.Activity
import android.app.ActivityManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import android.util.Log
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import com.refocusagain.refocus_again.MainActivity
import com.refocusagain.refocus_again.apps.InstalledAppsProvider
import com.refocusagain.refocus_again.blocking.EssentialApps
import com.refocusagain.refocus_again.blocking.NotificationBlockController
import com.refocusagain.refocus_again.blocking.SessionStateManager
import com.refocusagain.refocus_again.blocking.UsageAccess
import com.refocusagain.refocus_again.service.FocusBlockerService
import com.refocusagain.refocus_again.service.RefocusNotificationListener
import com.refocusagain.refocus_again.ui.VideoActivity
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch

class RefocusNativeBridge(private val context: Context, private val activity: Activity?) : MethodChannel.MethodCallHandler {

    companion object {
        const val CHANNEL_NAME = "com.refocusagain.app/bridge"
        private const val TAG = "RefocusNativeBridge"
        private const val REQUEST_POST_NOTIFICATIONS = 4711

        fun registerWith(messenger: BinaryMessenger, context: Context, activity: Activity?): RefocusNativeBridge {
            val channel = MethodChannel(messenger, CHANNEL_NAME)
            val bridge = RefocusNativeBridge(context, activity)
            channel.setMethodCallHandler(bridge)
            return bridge
        }
    }

    private val scope = CoroutineScope(Dispatchers.Main)

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "canShowBlockScreen" -> {
                result.success(Settings.canDrawOverlays(context))
            }
            "openBlockScreenSettings" -> {
                openAppSettingsPage(Settings.ACTION_MANAGE_OVERLAY_PERMISSION)
                result.success(true)
            }
            "requestNotificationPermission" -> {
                requestNotificationPermission()
                result.success(true)
            }
            "getSessionStats" -> {
                result.success(
                    mapOf(
                        "blockedAttempts" to SessionStateManager.getBlockedAttempts(context),
                        "unprotectedSeconds" to SessionStateManager.getUnprotectedMillis(context) / 1000,
                        "breaksLeft" to SessionStateManager.getBreaksLeft(context)
                    )
                )
            }
            "getInstalledApps" -> {
                scope.launch {
                    try {
                        val apps = InstalledAppsProvider.getInstalledApps(context)
                        result.success(apps)
                    } catch (e: Exception) {
                        result.error("APP_DISCOVERY_ERROR", e.message, null)
                    }
                }
            }
            "startBlocking" -> {
                if (!UsageAccess.isGranted(context)) {
                    result.error("USAGE_ACCESS_MISSING", "Usage Access is off, so apps cannot be blocked.", null)
                    return
                }
                try {
                    val sessionId = call.argument<String>("sessionId") ?: ""
                    val startTimeEpochMs = (call.argument<Number>("startTimeEpochMs"))?.toLong() ?: System.currentTimeMillis()
                    val endTimeEpochMs = (call.argument<Number>("endTimeEpochMs"))?.toLong() ?: 0L
                    val durationSeconds = (call.argument<Number>("durationSeconds"))?.toLong() ?: 0L
                    val blockedPackages = call.argument<List<String>>("blockedPackages") ?: emptyList()
                    val isStrict = call.argument<Boolean>("isStrict") ?: false
                    val strictModeType = (call.argument<Number>("strictModeType"))?.toInt() ?: if (isStrict) 1 else 0
                    val label = call.argument<String>("label")

                    SessionStateManager.saveSession(
                        context,
                        sessionId,
                        startTimeEpochMs,
                        endTimeEpochMs,
                        durationSeconds,
                        EssentialApps.removeEssential(context, blockedPackages),
                        isStrict,
                        label,
                        strictModeType
                    )

                    FocusBlockerService.startService(context)
                    result.success(true)
                } catch (e: Exception) {
                    result.error("START_BLOCKING_ERROR", e.message, null)
                }
            }
            "stopBlocking" -> {
                try {
                    SessionStateManager.clearSession(context)
                    FocusBlockerService.stopService(context)
                    result.success(true)
                } catch (e: Exception) {
                    result.error("STOP_BLOCKING_ERROR", e.message, null)
                }
            }
            "isBlockingActive" -> {
                result.success(SessionStateManager.isSessionActive(context))
            }
            "getActiveSessionState" -> {
                val session = SessionStateManager.getActiveSessionData(context)
                // Android or the user may have stopped the service; opening Refocus picks it up again.
                if (session != null && !FocusBlockerService.isRunning) FocusBlockerService.startService(context)
                result.success(session)
            }
            "isIgnoringBatteryOptimizations" -> {
                result.success(isIgnoringBatteryOptimizations())
            }
            "requestBatteryOptimizationExemption" -> {
                requestBatteryOptimizationExemption()
                result.success(true)
            }
            "hasNotificationPermission" -> {
                result.success(hasNotificationPermission())
            }
            "getNotificationPermissionStatus", "isNotificationListenerEnabled" -> {
                result.success(isNotificationListenerEnabled())
            }
            "requestNotificationAccess", "openNotificationListenerSettings" -> {
                openNotificationListenerSettings()
                result.success(true)
            }
            "isNotificationBlockingEnabled" -> {
                result.success(NotificationBlockController.isNotificationBlockingEnabled(context))
            }
            "setNotificationBlockingEnabled" -> {
                val enabled = call.argument<Boolean>("enabled") ?: true
                NotificationBlockController.setNotificationBlockingEnabled(context, enabled)
                result.success(true)
            }
            "hasUsageStatsPermission" -> {
                result.success(UsageAccess.isGranted(context))
            }
            "openUsageStatsSettings" -> {
                openAppSettingsPage(Settings.ACTION_USAGE_ACCESS_SETTINGS)
                result.success(true)
            }
            "playVideo" -> {
                val id = call.argument<String>("id") ?: ""
                context.startActivity(
                    Intent(context, VideoActivity::class.java)
                        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        .putExtra(VideoActivity.EXTRA_ID, id)
                        .putExtra(VideoActivity.EXTRA_IS_PLAYLIST, call.argument<Boolean>("isPlaylist") ?: false)
                        .putExtra(VideoActivity.EXTRA_TITLE, call.argument<String>("title") ?: "")
                )
                result.success(true)
            }
            "takeSharedText" -> {
                result.success((activity as? MainActivity)?.takeSharedText())
            }
            "openUrl" -> {
                val url = Uri.parse(call.argument<String>("url") ?: "")
                try {
                    context.startActivity(Intent(Intent.ACTION_VIEW, url).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                    result.success(true)
                } catch (_: Exception) {
                    result.success(false)
                }
            }
            "getAppVersion" -> {
                result.success(context.packageManager.getPackageInfo(context.packageName, 0).versionName)
            }
            // Screen Pinning (Lock Task Mode)
            "startScreenPinning", "startLockTask" -> {
                try {
                    if (activity != null) {
                        activity.startLockTask()
                        Log.d(TAG, "Screen pinning (LockTask) started successfully")
                        result.success(true)
                    } else {
                        Log.w(TAG, "Cannot startLockTask: Activity is null")
                        result.success(false)
                    }
                } catch (e: Exception) {
                    Log.e(TAG, "Failed to startLockTask: ${e.message}", e)
                    result.error("SCREEN_PINNING_ERROR", e.message, null)
                }
            }
            "stopScreenPinning", "stopLockTask" -> {
                try {
                    if (activity != null) {
                        activity.stopLockTask()
                        Log.d(TAG, "Screen pinning (LockTask) stopped successfully")
                        result.success(true)
                    } else {
                        result.success(false)
                    }
                } catch (e: Exception) {
                    // Safe catch if not currently in lock task mode
                    Log.d(TAG, "stopLockTask exception (normal if not pinned): ${e.message}")
                    result.success(false)
                }
            }
            "isInLockTaskMode" -> {
                result.success(isInLockTaskMode())
            }
            "isScreenPinningSupported", "isScreenPinningEnabled" -> {
                result.success(isScreenPinningEnabled())
            }
            "openScreenPinningSettings" -> {
                openScreenPinningSettings()
                result.success(true)
            }
            else -> {
                result.notImplemented()
            }
        }
    }

    /** Opens a per-app permission page, or the full list on phones that reject the package link. */
    private fun openAppSettingsPage(action: String) {
        val forThisApp = Intent(action, Uri.parse("package:${context.packageName}"))
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        try {
            context.startActivity(forThisApp)
        } catch (_: Exception) {
            context.startActivity(Intent(action).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        }
    }

    private fun requestNotificationPermission() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU && activity != null) {
            ActivityCompat.requestPermissions(
                activity,
                arrayOf(android.Manifest.permission.POST_NOTIFICATIONS),
                REQUEST_POST_NOTIFICATIONS
            )
        }
    }

    private fun isIgnoringBatteryOptimizations(): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            val powerManager = context.getSystemService(Context.POWER_SERVICE) as? PowerManager
            return powerManager?.isIgnoringBatteryOptimizations(context.packageName) == true
        }
        return true
    }

    private fun requestBatteryOptimizationExemption() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            try {
                val intent = Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS).apply {
                    data = Uri.parse("package:${context.packageName}")
                    flags = Intent.FLAG_ACTIVITY_NEW_TASK
                }
                context.startActivity(intent)
            } catch (_: Exception) {
                val fallbackIntent = Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS).apply {
                    flags = Intent.FLAG_ACTIVITY_NEW_TASK
                }
                context.startActivity(fallbackIntent)
            }
        }
    }

    private fun hasNotificationPermission(): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            ContextCompat.checkSelfPermission(
                context,
                android.Manifest.permission.POST_NOTIFICATIONS
            ) == PackageManager.PERMISSION_GRANTED
        } else {
            true
        }
    }

    private fun isNotificationListenerEnabled(): Boolean {
        if (RefocusNotificationListener.isListenerConnected) return true
        val enabledListeners = Settings.Secure.getString(
            context.contentResolver,
            "enabled_notification_listeners"
        ) ?: return false

        val expectedComponent = ComponentName(context, RefocusNotificationListener::class.java).flattenToString()
        return enabledListeners.contains(expectedComponent) ||
                enabledListeners.contains(RefocusNotificationListener::class.java.simpleName)
    }

    private fun openNotificationListenerSettings() {
        val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP_MR1) {
            Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS)
        } else {
            Intent("android.settings.ACTION_NOTIFICATION_LISTENER_SETTINGS")
        }.apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK
        }
        context.startActivity(intent)
    }

    // Screen Pinning Helpers
    private fun isScreenPinningEnabled(): Boolean {
        return try {
            val lockToApp = Settings.System.getInt(context.contentResolver, "lock_to_app_enabled", -1)
            if (lockToApp != -1) {
                lockToApp == 1
            } else {
                val secureLockToApp = Settings.Secure.getInt(context.contentResolver, "lock_to_app_enabled", -1)
                if (secureLockToApp != -1) {
                    secureLockToApp == 1
                } else {
                    true
                }
            }
        } catch (_: Exception) {
            true
        }
    }

    private fun isInLockTaskMode(): Boolean {
        val am = context.getSystemService(Context.ACTIVITY_SERVICE) as? ActivityManager ?: return false
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            am.lockTaskModeState != ActivityManager.LOCK_TASK_MODE_NONE
        } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
            @Suppress("DEPRECATION")
            am.isInLockTaskMode
        } else {
            false
        }
    }

    private fun openScreenPinningSettings() {
        try {
            val intent = Intent(Settings.ACTION_SECURITY_SETTINGS).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK
            }
            context.startActivity(intent)
        } catch (_: Exception) {
            val intent = Intent(Settings.ACTION_SETTINGS).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK
            }
            context.startActivity(intent)
        }
    }

}

