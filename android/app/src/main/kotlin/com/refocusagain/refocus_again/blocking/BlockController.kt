package com.refocusagain.refocus_again.blocking

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.provider.Settings
import androidx.core.app.NotificationCompat
import com.refocusagain.refocus_again.MainActivity
import com.refocusagain.refocus_again.R
import com.refocusagain.refocus_again.ui.BlockActivity

object BlockController {
    private const val DEBOUNCE_MS = 1_500L
    private const val NUDGE_CHANNEL_ID = "focus_nudge_channel"
    private const val NUDGE_NOTIFICATION_ID = 1002
    private const val GUARD_NOTIFICATION_ID = 1004
    private const val UNINSTALL_NOTIFICATION_ID = 1005

    private var lastBlockedPackage: String? = null
    private var lastBlockTimestamp: Long = 0L

    /** Called with the app now on screen. Returns true when that app is blocked. */
    @Synchronized
    fun checkAndBlock(context: Context, packageName: String?): Boolean {
        if (packageName.isNullOrBlank() || packageName == context.packageName) {
            lastBlockedPackage = null
            return false
        }
        if (!SessionStateManager.isPackageBlocked(context, packageName) ||
            SessionStateManager.isOnBreak(context, packageName) ||
            EssentialApps.isEssential(context, packageName)
        ) {
            lastBlockedPackage = null
            return false
        }

        val now = System.currentTimeMillis()
        val isSameVisit = packageName == lastBlockedPackage
        if (isSameVisit && now - lastBlockTimestamp in 0 until DEBOUNCE_MS) return true

        // Retries for an app that is still open are not new attempts by the user.
        if (!isSameVisit) SessionStateManager.recordBlockedAttempt(context)

        val intent = Intent(context, BlockActivity::class.java).apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
            putExtra(BlockActivity.EXTRA_BLOCKED_PACKAGE, packageName)
            putExtra(BlockActivity.EXTRA_BLOCKED_APP_NAME, appLabel(context, packageName))
        }
        if (Settings.canDrawOverlays(context)) {
            context.startActivity(intent)
        } else if (!isSameVisit) {
            // Android ignores background activity starts without this permission, so nudge instead.
            postNudge(context, packageName, intent)
        }

        lastBlockedPackage = packageName
        lastBlockTimestamp = now
        return true
    }

    fun clearNudge(context: Context) {
        context.getSystemService(NotificationManager::class.java).cancel(NUDGE_NOTIFICATION_ID)
    }

    /** Usage Access was switched off mid-session: say so, and offer the way back. */
    fun showProtectionOff(context: Context) {
        val intent = Intent(context, BlockActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
            .putExtra(BlockActivity.EXTRA_PROTECTION_OFF, true)
        if (Settings.canDrawOverlays(context)) context.startActivity(intent)
        postAlert(
            context,
            GUARD_NOTIFICATION_ID,
            context.getString(R.string.guard_title),
            context.getString(R.string.guard_text),
            PendingIntent.getActivity(
                context, 2, intent, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
        )
    }

    fun clearProtectionOff(context: Context) {
        context.getSystemService(NotificationManager::class.java).cancel(GUARD_NOTIFICATION_ID)
    }

    fun remindAboutUninstall(context: Context) {
        val minutes = (SessionStateManager.getRemainingMillis(context) + 59_999) / 60_000
        val left = if (minutes >= 60) "${minutes / 60}h ${minutes % 60}m" else "${minutes}m"
        postAlert(
            context,
            UNINSTALL_NOTIFICATION_ID,
            context.getString(R.string.uninstall_title, left),
            context.getString(R.string.uninstall_text),
            PendingIntent.getActivity(
                context, 3, Intent(context, MainActivity::class.java),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
        )
    }

    private fun postNudge(context: Context, packageName: String, intent: Intent) {
        postAlert(
            context,
            NUDGE_NOTIFICATION_ID,
            context.getString(R.string.nudge_title, appLabel(context, packageName)),
            context.getString(R.string.nudge_text),
            PendingIntent.getActivity(
                context, 1, intent, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
        )
    }

    private fun postAlert(context: Context, id: Int, title: String, text: String, open: PendingIntent) {
        val manager = context.getSystemService(NotificationManager::class.java)
        manager.createNotificationChannel(
            NotificationChannel(
                NUDGE_CHANNEL_ID,
                context.getString(R.string.nudge_channel_name),
                NotificationManager.IMPORTANCE_HIGH
            )
        )
        manager.notify(
            id,
            NotificationCompat.Builder(context, NUDGE_CHANNEL_ID)
                .setSmallIcon(R.drawable.ic_hourglass)
                .setContentTitle(title)
                .setContentText(text)
                .setStyle(NotificationCompat.BigTextStyle().bigText(text))
                .setPriority(NotificationCompat.PRIORITY_HIGH)
                .setAutoCancel(true)
                .setContentIntent(open)
                .build()
        )
    }

    private fun appLabel(context: Context, packageName: String): String = try {
        val pm = context.packageManager
        pm.getApplicationLabel(pm.getApplicationInfo(packageName, 0)).toString()
    } catch (_: PackageManager.NameNotFoundException) {
        packageName
    }
}
