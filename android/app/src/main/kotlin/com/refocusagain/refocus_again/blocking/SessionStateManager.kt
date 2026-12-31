package com.refocusagain.refocus_again.blocking

import android.content.Context
import android.content.SharedPreferences
import android.os.SystemClock
import android.provider.Settings
import org.json.JSONArray

object SessionStateManager {
    private const val PREFS_NAME = "refocus_session_prefs"
    private const val KEY_SESSION_ID = "refocus_session_id"
    private const val KEY_START_TIME = "refocus_start_time"
    private const val KEY_END_TIME = "refocus_end_time"
    private const val KEY_DURATION_SECONDS = "refocus_duration_seconds"
    private const val KEY_BLOCKED_PACKAGES = "refocus_blocked_packages"
    private const val KEY_IS_STRICT = "refocus_is_strict"
    private const val KEY_STRICT_MODE_TYPE = "refocus_strict_mode_type"
    private const val KEY_IS_ACTIVE = "refocus_is_active"
    private const val KEY_SESSION_LABEL = "refocus_session_label"

    private const val KEY_ATTEMPTS = "refocus_blocked_attempts"
    private const val KEY_BREAKS_USED = "refocus_breaks_used"
    private const val KEY_BREAK_PACKAGE = "refocus_break_package"
    private const val KEY_BREAK_UNTIL = "refocus_break_until"
    private const val KEY_UNPROTECTED_MS = "refocus_unprotected_ms"
    private const val KEY_ANCHOR_WALL = "refocus_anchor_wall"
    private const val KEY_ANCHOR_ELAPSED = "refocus_anchor_elapsed"
    private const val KEY_ANCHOR_BOOT = "refocus_anchor_boot"

    private fun getPrefs(context: Context): SharedPreferences {
        return context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
    }

    fun saveSession(
        context: Context,
        sessionId: String,
        startTimeEpochMs: Long,
        endTimeEpochMs: Long,
        durationSeconds: Long,
        blockedPackages: List<String>,
        isStrict: Boolean,
        label: String? = null,
        strictModeType: Int = if (isStrict) 1 else 0
    ) {
        val jsonArray = JSONArray(blockedPackages)
        getPrefs(context).edit().apply {
            putString(KEY_SESSION_ID, sessionId)
            putLong(KEY_START_TIME, startTimeEpochMs)
            putLong(KEY_END_TIME, endTimeEpochMs)
            putLong(KEY_DURATION_SECONDS, durationSeconds)
            putString(KEY_BLOCKED_PACKAGES, jsonArray.toString())
            putBoolean(KEY_IS_STRICT, isStrict || strictModeType > 0)
            putInt(KEY_STRICT_MODE_TYPE, strictModeType)
            putBoolean(KEY_IS_ACTIVE, true)
            putString(KEY_SESSION_LABEL, label ?: "")
            putInt(KEY_ATTEMPTS, 0)
            putInt(KEY_BREAKS_USED, 0)
            putLong(KEY_UNPROTECTED_MS, 0L)
            remove(KEY_BREAK_PACKAGE)
            remove(KEY_BREAK_UNTIL)
            putAnchor(context)
            apply()
        }
    }

    private fun bootCount(context: Context): Int =
        Settings.Global.getInt(context.contentResolver, Settings.Global.BOOT_COUNT, 0)

    private fun SharedPreferences.Editor.putAnchor(context: Context): SharedPreferences.Editor = this
        .putLong(KEY_ANCHOR_WALL, System.currentTimeMillis())
        .putLong(KEY_ANCHOR_ELAPSED, SystemClock.elapsedRealtime())
        .putInt(KEY_ANCHOR_BOOT, bootCount(context))

    /** Moves the session along with the phone's clock, so changing the clock cannot end it early. */
    @Synchronized
    private fun followClockChanges(context: Context) {
        val prefs = getPrefs(context)
        if (prefs.getInt(KEY_ANCHOR_BOOT, -1) != bootCount(context)) {
            // The monotonic clock restarted with the phone, so begin measuring again from here.
            prefs.edit().putAnchor(context).apply()
            return
        }
        val drift = SessionClock.drift(
            prefs.getLong(KEY_ANCHOR_WALL, 0L),
            prefs.getLong(KEY_ANCHOR_ELAPSED, 0L),
            System.currentTimeMillis(),
            SystemClock.elapsedRealtime()
        )
        if (drift == 0L) return
        prefs.edit()
            .putLong(KEY_START_TIME, prefs.getLong(KEY_START_TIME, 0L) + drift)
            .putLong(KEY_END_TIME, prefs.getLong(KEY_END_TIME, 0L) + drift)
            .remove(KEY_BREAK_UNTIL)
            .putAnchor(context)
            .apply()
    }

    /** Time this session ran while nothing could be blocked. Kept after the session ends. */
    fun getUnprotectedMillis(context: Context): Long = getPrefs(context).getLong(KEY_UNPROTECTED_MS, 0L)

    fun setUnprotectedMillis(context: Context, millis: Long) {
        getPrefs(context).edit().putLong(KEY_UNPROTECTED_MS, millis).apply()
    }

    fun clearSession(context: Context) {
        getPrefs(context).edit().apply {
            putBoolean(KEY_IS_ACTIVE, false)
            putString(KEY_SESSION_ID, "")
            putLong(KEY_START_TIME, 0L)
            putLong(KEY_END_TIME, 0L)
            putString(KEY_BLOCKED_PACKAGES, "[]")
            putBoolean(KEY_IS_STRICT, false)
            putInt(KEY_STRICT_MODE_TYPE, 0)
            putString(KEY_SESSION_LABEL, "")
            remove(KEY_BREAK_PACKAGE)
            remove(KEY_BREAK_UNTIL)
            // The attempt count stays so the completion screen can show it.
            apply()
        }
    }

    fun getStrictModeType(context: Context): Int {
        val prefs = getPrefs(context)
        return if (prefs.contains(KEY_STRICT_MODE_TYPE)) {
            prefs.getInt(KEY_STRICT_MODE_TYPE, 0)
        } else {
            if (prefs.getBoolean(KEY_IS_STRICT, false)) 1 else 0
        }
    }

    fun isSessionActive(context: Context): Boolean {
        val prefs = getPrefs(context)
        val isActive = prefs.getBoolean(KEY_IS_ACTIVE, false)
        if (!isActive) return false
        followClockChanges(context)

        val endTime = prefs.getLong(KEY_END_TIME, 0L)
        val now = System.currentTimeMillis()
        if (now >= endTime) {
            // Session expired naturally
            clearSession(context)
            return false
        }
        return true
    }

    fun getRemainingMillis(context: Context): Long {
        val prefs = getPrefs(context)
        if (!isSessionActive(context)) return 0L
        val endTime = prefs.getLong(KEY_END_TIME, 0L)
        val remaining = endTime - System.currentTimeMillis()
        return if (remaining > 0) remaining else 0L
    }

    fun getEndTime(context: Context): Long {
        return getPrefs(context).getLong(KEY_END_TIME, 0L)
    }

    fun getBlockedPackages(context: Context): Set<String> {
        val prefs = getPrefs(context)
        val jsonString = prefs.getString(KEY_BLOCKED_PACKAGES, "[]") ?: "[]"
        val set = mutableSetOf<String>()
        try {
            val jsonArray = JSONArray(jsonString)
            for (i in 0 until jsonArray.length()) {
                val pkg = jsonArray.getString(i)?.trim()
                if (!pkg.isNullOrEmpty()) {
                    set.add(pkg)
                }
            }
        } catch (_: Exception) {
        }
        return set
    }

    fun isPackageBlocked(context: Context, packageName: String): Boolean {
        if (!isSessionActive(context)) return false
        val blocked = getBlockedPackages(context)
        val cleanPkg = packageName.trim()
        return blocked.any { it.equals(cleanPkg, ignoreCase = true) }
    }

    fun recordBlockedAttempt(context: Context) {
        val prefs = getPrefs(context)
        prefs.edit().putInt(KEY_ATTEMPTS, prefs.getInt(KEY_ATTEMPTS, 0) + 1).apply()
    }

    /** Blocked opens in the current session, or in the last one if none is running. */
    fun getBlockedAttempts(context: Context): Int = getPrefs(context).getInt(KEY_ATTEMPTS, 0)

    fun getBreaksLeft(context: Context): Int = BreakPolicy.breaksLeft(
        getStrictModeType(context),
        getPrefs(context).getInt(KEY_BREAKS_USED, 0)
    )

    fun startBreak(context: Context, packageName: String): Boolean {
        if (!isSessionActive(context) || getBreaksLeft(context) <= 0) return false
        val prefs = getPrefs(context)
        prefs.edit()
            .putInt(KEY_BREAKS_USED, prefs.getInt(KEY_BREAKS_USED, 0) + 1)
            .putString(KEY_BREAK_PACKAGE, packageName)
            .putLong(KEY_BREAK_UNTIL, System.currentTimeMillis() + BreakPolicy.BREAK_DURATION_MS)
            .apply()
        return true
    }

    fun isOnBreak(context: Context, packageName: String): Boolean {
        val prefs = getPrefs(context)
        return BreakPolicy.isOnBreak(
            packageName,
            prefs.getString(KEY_BREAK_PACKAGE, null),
            prefs.getLong(KEY_BREAK_UNTIL, 0L),
            System.currentTimeMillis()
        )
    }

    fun getActiveSessionData(context: Context): Map<String, Any?>? {
        val prefs = getPrefs(context)
        if (!isSessionActive(context)) return null

        val blockedList = mutableListOf<String>()
        val jsonString = prefs.getString(KEY_BLOCKED_PACKAGES, "[]") ?: "[]"
        try {
            val jsonArray = JSONArray(jsonString)
            for (i in 0 until jsonArray.length()) {
                blockedList.add(jsonArray.getString(i))
            }
        } catch (_: Exception) {}

        return mapOf(
            "id" to prefs.getString(KEY_SESSION_ID, ""),
            "startTime" to prefs.getLong(KEY_START_TIME, 0L),
            "endTime" to prefs.getLong(KEY_END_TIME, 0L),
            "durationSeconds" to prefs.getLong(KEY_DURATION_SECONDS, 0L),
            "blockedPackages" to blockedList,
            "isStrict" to prefs.getBoolean(KEY_IS_STRICT, false),
            "strictModeType" to getStrictModeType(context),
            "label" to prefs.getString(KEY_SESSION_LABEL, ""),
            "remainingSeconds" to (getRemainingMillis(context) / 1000)
        )
    }
}
