package com.refocusagain.refocus_again.service

import android.content.ComponentName
import android.content.Context
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import android.util.Log
import com.refocusagain.refocus_again.blocking.NotificationBlockController
import com.refocusagain.refocus_again.blocking.SessionStateManager

class RefocusNotificationListener : NotificationListenerService() {

    companion object {
        private const val TAG = "RefocusNotifListener"
        var isListenerConnected = false
            private set

        private fun component(context: Context) =
            ComponentName(context, RefocusNotificationListener::class.java)

        /** Listen only while a focus session is running. */
        fun connectForSession(context: Context) {
            if (isListenerConnected) return
            try {
                requestRebind(component(context))
            } catch (e: Exception) {
                Log.w(TAG, "Could not rebind notification listener: ${e.message}")
            }
        }
    }

    override fun onListenerConnected() {
        super.onListenerConnected()
        isListenerConnected = true
        Log.d(TAG, "RefocusNotificationListener connected and ready")
        if (!SessionStateManager.isSessionActive(this)) {
            disconnect()
        } else if (!FocusBlockerService.isRunning) {
            // Android reconnects this listener right after a restart, often well before BootReceiver runs.
            try {
                FocusBlockerService.startService(this)
            } catch (e: Exception) {
                Log.w(TAG, "Blocker not started yet, BootReceiver will do it: ${e.message}")
            }
        }
    }

    private fun disconnect() {
        // Android keeps the grant; this only stops delivery until the next session.
        isListenerConnected = false
        try {
            requestUnbind()
        } catch (e: Exception) {
            Log.w(TAG, "Could not unbind notification listener: ${e.message}")
        }
    }

    override fun onListenerDisconnected() {
        super.onListenerDisconnected()
        isListenerConnected = false
        Log.d(TAG, "RefocusNotificationListener disconnected")
    }

    override fun onNotificationPosted(sbn: StatusBarNotification?) {
        super.onNotificationPosted(sbn)
        if (sbn == null) return
        if (!SessionStateManager.isSessionActive(this)) {
            disconnect()
            return
        }

        try {
            val pkg = sbn.packageName ?: "unknown"
            val shouldSuppress = NotificationBlockController.shouldSuppressNotification(this, sbn)
            Log.d(TAG, "Incoming notification from '$pkg' -> suppress = $shouldSuppress")

            if (shouldSuppress) {
                // Cancel notification so it doesn't distract the user during active focus
                if (sbn.key != null) {
                    cancelNotification(sbn.key)
                } else {
                    @Suppress("DEPRECATION")
                    cancelNotification(sbn.packageName, sbn.tag, sbn.id)
                }
                Log.d(TAG, "Successfully cancelled notification from '$pkg' (key=${sbn.key})")
            }
        } catch (e: Exception) {
            Log.e(TAG, "Error suppressing notification: ${e.message}", e)
        }
    }
}
