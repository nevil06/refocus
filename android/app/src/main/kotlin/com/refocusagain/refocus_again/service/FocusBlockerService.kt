package com.refocusagain.refocus_again.service

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.app.usage.UsageStatsManager
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import android.os.SystemClock
import android.util.Log
import androidx.core.app.NotificationCompat
import androidx.core.app.ServiceCompat
import androidx.core.content.ContextCompat
import com.refocusagain.refocus_again.MainActivity
import com.refocusagain.refocus_again.R
import com.refocusagain.refocus_again.blocking.BlockController
import com.refocusagain.refocus_again.blocking.ForegroundAppTracker
import com.refocusagain.refocus_again.blocking.ProtectionGuard
import com.refocusagain.refocus_again.blocking.SessionStateManager
import com.refocusagain.refocus_again.blocking.UsageAccess
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.delay
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch
import java.util.concurrent.atomic.AtomicLong

/**
 * Runs only while a focus session is active. Watches which app is on screen and hands it to
 * [BlockController]. Nothing from Refocus runs in the background between sessions.
 */
class FocusBlockerService : Service() {

    companion object {
        private const val TAG = "FocusBlockerService"
        const val CHANNEL_ID = "focus_blocker_channel"
        private const val DONE_CHANNEL_ID = "focus_done_channel"
        const val NOTIFICATION_ID = 1001
        private const val DONE_NOTIFICATION_ID = 1003

        const val ACTION_START = "com.refocusagain.action.START_FOCUS"
        const val ACTION_STOP = "com.refocusagain.action.STOP_FOCUS"

        private const val POLL_SCREEN_ON_MS = 500L
        private const val POLL_SCREEN_OFF_MS = 3_000L

        // The Flutter timer counts whole seconds, so it can finish up to a second early.
        private const val END_TOLERANCE_MS = 1_500L

        @Volatile
        var isRunning = false
            private set

        fun startService(context: Context) {
            val intent = Intent(context, FocusBlockerService::class.java).setAction(ACTION_START)
            ContextCompat.startForegroundService(context, intent)
        }

        fun stopService(context: Context) {
            context.startService(Intent(context, FocusBlockerService::class.java).setAction(ACTION_STOP))
        }
    }

    private val serviceScope = CoroutineScope(Dispatchers.Default + SupervisorJob())
    private var watchJob: Job? = null

    /** End of the session being watched, 0 once its end has been handled. */
    private val sessionEndTime = AtomicLong(0L)

    override fun onCreate() {
        super.onCreate()
        isRunning = true
        createNotificationChannels()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_STOP) {
            // The Flutter timer also runs in the background and usually gets here first.
            notifyIfFinished()
            shutDown()
            return START_NOT_STICKY
        }
        // Android kills the app if a foreground start is not acknowledged, so do this before any check.
        startForegroundTask()
        if (!SessionStateManager.isSessionActive(this)) {
            shutDown()
            return START_NOT_STICKY
        }
        RefocusNotificationListener.connectForSession(this)
        startWatching()
        return START_STICKY
    }

    override fun onBind(intent: Intent?): IBinder? = null

    private fun startWatching() {
        watchJob?.cancel()
        sessionEndTime.set(SessionStateManager.getEndTime(this))
        watchJob = serviceScope.launch {
            val tracker = ForegroundAppTracker(getSystemService(UsageStatsManager::class.java))
            val power = getSystemService(PowerManager::class.java)
            val guard = ProtectionGuard(SessionStateManager.getUnprotectedMillis(this@FocusBlockerService))
            var hadUsageAccess = true
            var remindedAboutUninstall = false

            while (isActive) {
                val context = this@FocusBlockerService
                if (!SessionStateManager.isSessionActive(context)) {
                    notifyIfFinished()
                    shutDown()
                    break
                }

                val hasUsageAccess = UsageAccess.isGranted(context)
                val endTime = SessionStateManager.getEndTime(context)
                val endTimeMoved = sessionEndTime.getAndSet(endTime) != endTime
                if (hasUsageAccess != hadUsageAccess || endTimeMoved) {
                    // Say so rather than show "blocked" while nothing is being blocked.
                    getSystemService(NotificationManager::class.java)
                        .notify(NOTIFICATION_ID, buildNotification(hasUsageAccess))
                }

                if (guard.onCheck(hasUsageAccess, power.isInteractive, SystemClock.elapsedRealtime())) {
                    BlockController.showProtectionOff(context)
                }
                if (!hasUsageAccess) {
                    SessionStateManager.setUnprotectedMillis(context, guard.unprotectedMs)
                } else if (!hadUsageAccess) {
                    BlockController.clearProtectionOff(context)
                }
                hadUsageAccess = hasUsageAccess

                if (hasUsageAccess && power.isInteractive) {
                    try {
                        BlockController.checkAndBlock(context, tracker.currentPackage())
                        // A reminder only. Play does not allow an app to stop its own removal.
                        val uninstalling = tracker.isUninstallDialogOpen
                        if (uninstalling && !remindedAboutUninstall) BlockController.remindAboutUninstall(context)
                        remindedAboutUninstall = uninstalling
                    } catch (e: Exception) {
                        Log.w(TAG, "Foreground check failed, retrying: ${e.message}")
                    }
                }
                delay(if (power.isInteractive) POLL_SCREEN_ON_MS else POLL_SCREEN_OFF_MS)
            }
        }
    }

    private fun createNotificationChannels() {
        val manager = getSystemService(NotificationManager::class.java)
        manager.createNotificationChannel(
            NotificationChannel(
                CHANNEL_ID, getString(R.string.notification_channel_name), NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = getString(R.string.notification_channel_desc)
                setShowBadge(false)
            }
        )
        manager.createNotificationChannel(
            NotificationChannel(
                DONE_CHANNEL_ID, getString(R.string.done_channel_name), NotificationManager.IMPORTANCE_DEFAULT
            )
        )
    }

    private fun openAppIntent(): PendingIntent = PendingIntent.getActivity(
        this,
        0,
        Intent(this, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
    )

    private fun buildNotification(hasUsageAccess: Boolean): Notification =
        NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle(getString(R.string.notification_title))
            .setContentText(
                getString(if (hasUsageAccess) R.string.notification_text else R.string.notification_text_usage_off)
            )
            .setSmallIcon(R.drawable.ic_hourglass)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            // The system draws the countdown, so no periodic updates are needed.
            .setWhen(SessionStateManager.getEndTime(this))
            .setShowWhen(true)
            .setUsesChronometer(true)
            .setChronometerCountDown(true)
            .setContentIntent(openAppIntent())
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setCategory(NotificationCompat.CATEGORY_SERVICE)
            .build()

    /** Tells the user the session is over, unless they stopped it early or are looking at Refocus. */
    private fun notifyIfFinished() {
        val endTime = sessionEndTime.getAndSet(0L)
        val finished = endTime > 0L && System.currentTimeMillis() >= endTime - END_TOLERANCE_MS
        if (finished && !MainActivity.isVisible) notifyDone()
    }

    private fun notifyDone() {
        val notification = NotificationCompat.Builder(this, DONE_CHANNEL_ID)
            .setContentTitle(getString(R.string.done_title))
            .setContentText(getString(R.string.done_text))
            .setSmallIcon(R.drawable.ic_hourglass)
            .setAutoCancel(true)
            .setContentIntent(openAppIntent())
            .build()
        getSystemService(NotificationManager::class.java).notify(DONE_NOTIFICATION_ID, notification)
    }

    private fun startForegroundTask() {
        val type = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE
        } else {
            0
        }
        ServiceCompat.startForeground(this, NOTIFICATION_ID, buildNotification(UsageAccess.isGranted(this)), type)
    }

    private fun shutDown() {
        BlockController.clearNudge(this)
        BlockController.clearProtectionOff(this)
        ServiceCompat.stopForeground(this, ServiceCompat.STOP_FOREGROUND_REMOVE)
        stopSelf()
    }

    override fun onDestroy() {
        isRunning = false
        serviceScope.cancel()
        super.onDestroy()
    }
}
