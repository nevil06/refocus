package com.refocusagain.refocus_again.blocking

import android.app.usage.UsageEvents
import android.app.usage.UsageStatsManager

/** Keeps the most recently resumed app. Pure logic, unit tested. */
class ForegroundState {
    var packageName: String? = null
        private set
    var className: String? = null
        private set
    var lastEventTime: Long = 0L
        private set

    fun onAppResumed(pkg: String, timestamp: Long, activity: String? = null) {
        // Queries overlap, so the same or older events are seen again and must not win.
        if (timestamp >= lastEventTime) {
            packageName = pkg
            className = activity
            lastEventTime = timestamp
        }
    }

    /** The clock moved backwards (manual change, time sync): old timestamps would mask new events. */
    fun resetIfClockWentBack(now: Long) {
        if (lastEventTime > now + CLOCK_TOLERANCE_MS) lastEventTime = 0L
    }

    private companion object {
        const val CLOCK_TOLERANCE_MS = 5_000L
    }
}

/**
 * Finds the app on screen through Usage Access. This reads app switches only: it cannot see screen
 * content or input, and unlike an accessibility service it does not trip payment app safety checks.
 */
class ForegroundAppTracker(private val usageStats: UsageStatsManager) {
    private val state = ForegroundState()

    /** Android's "Do you want to uninstall this app?" dialog, for whichever app it was opened. */
    val isUninstallDialogOpen: Boolean
        get() = isUninstallDialog(state.packageName, state.className)

    fun currentPackage(now: Long = System.currentTimeMillis()): String? {
        state.resetIfClockWentBack(now)
        val begin = if (state.lastEventTime == 0L) now - FIRST_LOOKBACK_MS else state.lastEventTime - OVERLAP_MS
        val events = usageStats.queryEvents(begin, now + OVERLAP_MS) ?: return state.packageName
        val event = UsageEvents.Event()
        while (events.hasNextEvent()) {
            events.getNextEvent(event)
            // Same value as ACTIVITY_RESUMED, which only exists from API 29.
            @Suppress("DEPRECATION")
            if (event.eventType == UsageEvents.Event.MOVE_TO_FOREGROUND) {
                event.packageName?.let { state.onAppResumed(it, event.timeStamp, event.className) }
            }
        }
        return state.packageName
    }

    companion object {
        private const val FIRST_LOOKBACK_MS = 60 * 60 * 1000L
        private const val OVERLAP_MS = 2_000L

        fun isUninstallDialog(packageName: String?, className: String?): Boolean =
            packageName?.endsWith(".packageinstaller") == true &&
                className?.contains("uninstall", ignoreCase = true) == true
    }
}
