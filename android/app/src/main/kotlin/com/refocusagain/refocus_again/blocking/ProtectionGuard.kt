package com.refocusagain.refocus_again.blocking

/**
 * Tracks the time a session ran without Usage Access, when nothing could be blocked. The timer keeps
 * running, but this time is not counted as focus. Pure logic, unit tested.
 */
class ProtectionGuard(unprotectedMs: Long = 0L) {
    var unprotectedMs: Long = unprotectedMs
        private set
    private var lastCheck: Long? = null
    private var lastReminder: Long? = null
    private var wasInteractive = true

    /** Call on every check with a monotonic time. Returns true when the user should be reminded. */
    fun onCheck(hasAccess: Boolean, isInteractive: Boolean, now: Long): Boolean {
        val screenJustOn = isInteractive && !wasInteractive
        wasInteractive = isInteractive
        if (hasAccess) {
            lastCheck = null
            lastReminder = null
            return false
        }
        lastCheck?.let { unprotectedMs += (now - it).coerceAtLeast(0L) }
        lastCheck = now
        if (!isInteractive) return false

        val last = lastReminder
        val due = last == null || screenJustOn || now - last >= REMIND_EVERY_MS
        if (due) lastReminder = now
        return due
    }

    companion object {
        const val REMIND_EVERY_MS = 3 * 60 * 1000L
    }
}
