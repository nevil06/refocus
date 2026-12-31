package com.refocusagain.refocus_again.blocking

import kotlin.math.abs

/**
 * Notices when the phone's clock was changed during a session. Sessions end at a wall-clock time,
 * so without this, moving the clock forward would end a 12 hour session at once.
 */
object SessionClock {
    // Automatic time sync makes small corrections; only real changes need handling.
    private const val TOLERANCE_MS = 30_000L

    /**
     * How far the wall clock moved away from the time that really passed.
     * [anchorWall] and [anchorElapsed] were read together earlier in the same boot.
     */
    fun drift(anchorWall: Long, anchorElapsed: Long, nowWall: Long, nowElapsed: Long): Long {
        val drift = nowWall - (anchorWall + (nowElapsed - anchorElapsed))
        return if (abs(drift) > TOLERANCE_MS) drift else 0L
    }
}
