package com.refocusagain.refocus_again.blocking

/** Rules for short breaks taken from the block screen. Pure logic, unit tested. */
object BreakPolicy {
    const val MAX_BREAKS_PER_SESSION = 2
    const val BREAK_DURATION_MS = 2 * 60 * 1000L
    const val PAUSE_BEFORE_BREAK_SECONDS = 10
    private const val STRICT_MODE_LOCKED = 2

    fun breaksLeft(strictModeType: Int, breaksUsed: Int): Int =
        if (strictModeType == STRICT_MODE_LOCKED) 0 else (MAX_BREAKS_PER_SESSION - breaksUsed).coerceAtLeast(0)

    /** A break covers only the one app it was taken for. */
    fun isOnBreak(packageName: String, breakPackage: String?, breakUntil: Long, now: Long): Boolean =
        now < breakUntil && breakUntil - now <= BREAK_DURATION_MS &&
            packageName.equals(breakPackage, ignoreCase = true)
}
