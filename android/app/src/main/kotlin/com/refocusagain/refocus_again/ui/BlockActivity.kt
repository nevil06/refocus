package com.refocusagain.refocus_again.ui

import android.app.Activity
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.view.View
import android.widget.ImageView
import android.widget.TextView
import androidx.core.content.ContextCompat
import androidx.core.view.ViewCompat
import androidx.core.view.WindowInsetsCompat
import com.refocusagain.refocus_again.MainActivity
import com.refocusagain.refocus_again.R
import com.refocusagain.refocus_again.blocking.BreakPolicy
import com.refocusagain.refocus_again.blocking.SessionStateManager
import com.refocusagain.refocus_again.blocking.UsageAccess
import java.util.Locale

class BlockActivity : Activity() {

    companion object {
        const val EXTRA_BLOCKED_PACKAGE = "extra_blocked_package"
        const val EXTRA_BLOCKED_APP_NAME = "extra_blocked_app_name"
        const val EXTRA_PROTECTION_OFF = "extra_protection_off"

        fun formatTime(totalSeconds: Long): String {
            val hours = totalSeconds / 3600
            val minutes = (totalSeconds % 3600) / 60
            val seconds = totalSeconds % 60
            return if (hours > 0) {
                String.format(Locale.getDefault(), "%d:%02d:%02d", hours, minutes, seconds)
            } else {
                String.format(Locale.getDefault(), "%02d:%02d", minutes, seconds)
            }
        }

        /** Android 15 and later draw apps behind the system bars. */
        fun applyInsets(root: View) {
            val left = root.paddingLeft
            val top = root.paddingTop
            val right = root.paddingRight
            val bottom = root.paddingBottom
            ViewCompat.setOnApplyWindowInsetsListener(root) { view, insets ->
                val bars = insets.getInsets(
                    WindowInsetsCompat.Type.systemBars() or WindowInsetsCompat.Type.displayCutout()
                )
                view.setPadding(left + bars.left, top + bars.top, right + bars.right, bottom + bars.bottom)
                insets
            }
        }
    }

    private val handler = Handler(Looper.getMainLooper())
    private lateinit var tvRemainingTime: TextView
    private lateinit var tvBlockedAppName: TextView
    private lateinit var ivBlockedAppIcon: ImageView
    private lateinit var btnBackToFocus: TextView
    private lateinit var tvBlockTitle: TextView
    private lateinit var btnExitToHome: TextView
    private lateinit var tvAttempts: TextView
    private lateinit var btnTakeBreak: TextView
    private var blockedPackage: String? = null
    private var blockedAppName: String = ""
    private var pauseSecondsLeft = 0
    private var isProtectionOff = false

    private val breakPauseRunnable = object : Runnable {
        override fun run() {
            pauseSecondsLeft--
            if (pauseSecondsLeft > 0) {
                btnTakeBreak.text = getString(R.string.break_wait, pauseSecondsLeft)
                handler.postDelayed(this, 1000L)
            } else {
                btnTakeBreak.text = getString(R.string.break_confirm, blockedAppName)
                btnTakeBreak.isEnabled = true
                btnTakeBreak.setOnClickListener { openBlockedAppForBreak() }
            }
        }
    }

    private val updateTimerRunnable = object : Runnable {
        override fun run() {
            updateRemainingTime()
            handler.postDelayed(this, 1000L)
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContentView(R.layout.activity_block)

        window.statusBarColor = ContextCompat.getColor(this, R.color.night)
        window.navigationBarColor = ContextCompat.getColor(this, R.color.night)
        applyInsets(findViewById(R.id.blockRoot))

        tvBlockedAppName = findViewById(R.id.tvBlockedAppName)
        tvRemainingTime = findViewById(R.id.tvRemainingTime)
        ivBlockedAppIcon = findViewById(R.id.ivBlockedAppIcon)
        btnBackToFocus = findViewById(R.id.btnBackToFocus)
        btnExitToHome = findViewById(R.id.btnExitToHome)
        tvAttempts = findViewById(R.id.tvAttempts)
        btnTakeBreak = findViewById(R.id.btnTakeBreak)

        tvBlockTitle = findViewById(R.id.tvBlockTitle)
        bindBlockedAppDetails(intent)

        btnBackToFocus.setOnClickListener {
            if (isProtectionOff) {
                openUsageAccessSettings()
                return@setOnClickListener
            }
            val mainIntent = Intent(this, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_REORDER_TO_FRONT
            }
            startActivity(mainIntent)
            finish()
        }

        btnExitToHome.setOnClickListener {
            navigateToHomeLauncher()
        }

        updateRemainingTime()
    }

    override fun onNewIntent(intent: Intent?) {
        super.onNewIntent(intent)
        setIntent(intent)
        bindBlockedAppDetails(intent)
        updateRemainingTime()
    }

    private fun openUsageAccessSettings() {
        val forThisApp = Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS, Uri.parse("package:$packageName"))
        try {
            startActivity(forThisApp)
        } catch (_: Exception) {
            startActivity(Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS))
        }
    }

    private fun showProtectionOff() {
        blockedPackage = null
        resetBreakOffer()
        tvBlockTitle.setText(R.string.guard_title)
        tvBlockedAppName.setText(R.string.guard_text)
        tvAttempts.text = ""
        ivBlockedAppIcon.setImageResource(R.drawable.ic_hourglass)
        btnBackToFocus.setText(R.string.guard_fix)
        btnExitToHome.setText(R.string.guard_later)
    }

    private fun bindBlockedAppDetails(intent: Intent?) {
        isProtectionOff = intent?.getBooleanExtra(EXTRA_PROTECTION_OFF, false) == true
        if (isProtectionOff) {
            showProtectionOff()
            return
        }
        btnBackToFocus.setText(R.string.block_back)
        btnExitToHome.setText(R.string.block_home)
        val appName = intent?.getStringExtra(EXTRA_BLOCKED_APP_NAME) ?: "This application"
        val packageName = intent?.getStringExtra(EXTRA_BLOCKED_PACKAGE)

        blockedPackage = packageName
        blockedAppName = appName
        resetBreakOffer()

        val attempts = SessionStateManager.getBlockedAttempts(this)
        tvAttempts.text = if (attempts <= 1) {
            getString(R.string.block_attempts_one)
        } else {
            getString(R.string.block_attempts_many, attempts)
        }

        tvBlockTitle.text = getString(R.string.block_title, appName)
        tvBlockedAppName.setText(R.string.block_text)

        if (!packageName.isNullOrBlank()) {
            try {
                val icon = packageManager.getApplicationIcon(packageName)
                ivBlockedAppIcon.setImageDrawable(icon)
            } catch (_: PackageManager.NameNotFoundException) {
                ivBlockedAppIcon.setImageResource(R.drawable.ic_hourglass)
            } catch (_: Exception) {
                ivBlockedAppIcon.setImageResource(R.drawable.ic_hourglass)
            }
        } else {
            ivBlockedAppIcon.setImageResource(R.drawable.ic_hourglass)
        }
    }

    override fun onResume() {
        super.onResume()
        if (isProtectionOff && UsageAccess.isGranted(this)) {
            finish()
            return
        }
        handler.post(updateTimerRunnable)
    }

    override fun onPause() {
        super.onPause()
        handler.removeCallbacks(updateTimerRunnable)
        // Leaving the screen restarts the pause; it only works if it is actually sat through.
        resetBreakOffer()
    }

    private fun resetBreakOffer() {
        handler.removeCallbacks(breakPauseRunnable)
        val breaksLeft = SessionStateManager.getBreaksLeft(this)
        btnTakeBreak.visibility = if (breaksLeft > 0 && blockedPackage != null) View.VISIBLE else View.GONE
        btnTakeBreak.isEnabled = true
        btnTakeBreak.text = getString(R.string.break_offer, breaksLeft)
        btnTakeBreak.setOnClickListener {
            pauseSecondsLeft = BreakPolicy.PAUSE_BEFORE_BREAK_SECONDS
            btnTakeBreak.isEnabled = false
            btnTakeBreak.text = getString(R.string.break_wait, pauseSecondsLeft)
            handler.postDelayed(breakPauseRunnable, 1000L)
        }
    }

    private fun openBlockedAppForBreak() {
        val pkg = blockedPackage ?: return
        val launch = packageManager.getLaunchIntentForPackage(pkg) ?: return
        if (SessionStateManager.startBreak(this, pkg)) startActivity(launch)
        finish()
    }

    private fun updateRemainingTime() {
        val remainingMillis = SessionStateManager.getRemainingMillis(this)
        if (remainingMillis <= 0) {
            // Focus session finished
            handler.removeCallbacks(updateTimerRunnable)
            finish()
            return
        }

        tvRemainingTime.text = formatTime(remainingMillis / 1000)
    }

    override fun onDestroy() {
        handler.removeCallbacksAndMessages(null)
        super.onDestroy()
    }

    private fun navigateToHomeLauncher() {
        val homeIntent = Intent(Intent.ACTION_MAIN).apply {
            addCategory(Intent.CATEGORY_HOME)
            flags = Intent.FLAG_ACTIVITY_NEW_TASK
        }
        startActivity(homeIntent)
        finish()
    }

    @Deprecated("Deprecated in Java")
    override fun onBackPressed() {
        // Go back to home launcher, never let back button penetrate to blocked app
        navigateToHomeLauncher()
    }
}
