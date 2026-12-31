package com.refocusagain.refocus_again.ui

import android.annotation.SuppressLint
import android.app.Activity
import android.content.Intent
import android.content.pm.ActivityInfo
import android.net.Uri
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.view.View
import android.view.WindowManager
import android.webkit.RenderProcessGoneDetail
import android.webkit.WebChromeClient
import android.webkit.WebResourceRequest
import android.webkit.WebView
import android.webkit.WebViewClient
import android.widget.FrameLayout
import android.widget.TextView
import com.refocusagain.refocus_again.R
import com.refocusagain.refocus_again.blocking.SessionStateManager

/**
 * Plays one saved YouTube video or playlist with YouTube's own embedded player. There is no feed and
 * no Shorts tab here. The player itself is left exactly as YouTube serves it, as their terms require.
 */
class VideoActivity : Activity() {

    companion object {
        const val EXTRA_ID = "video_id"
        const val EXTRA_IS_PLAYLIST = "is_playlist"
        const val EXTRA_TITLE = "title"
        private val VALID_ID = Regex("[A-Za-z0-9_-]{5,64}")
    }

    private lateinit var webView: WebView
    private lateinit var fullscreenHolder: FrameLayout
    private var fullscreenCallback: WebChromeClient.CustomViewCallback? = null
    private val handler = Handler(Looper.getMainLooper())
    private val tick = object : Runnable {
        override fun run() {
            val seconds = SessionStateManager.getRemainingMillis(this@VideoActivity) / 1000
            findViewById<TextView>(R.id.tvVideoTimeLeft).apply {
                visibility = if (seconds > 0) View.VISIBLE else View.GONE
                text = getString(R.string.video_time_left, BlockActivity.formatTime(seconds))
            }
            handler.postDelayed(this, 1000L)
        }
    }

    @SuppressLint("SetJavaScriptEnabled") // YouTube's player needs it; only the player page is loaded.
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val id = intent.getStringExtra(EXTRA_ID).orEmpty()
        if (!VALID_ID.matches(id)) {
            finish()
            return
        }
        setContentView(R.layout.activity_video)
        BlockActivity.applyInsets(findViewById(R.id.videoRoot))
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)

        fullscreenHolder = findViewById(R.id.fullscreenHolder)
        findViewById<TextView>(R.id.tvVideoTitle).text = intent.getStringExtra(EXTRA_TITLE)
        findViewById<View>(R.id.btnCloseVideo).setOnClickListener { finish() }

        webView = findViewById(R.id.webView)
        webView.settings.javaScriptEnabled = true
        webView.settings.domStorageEnabled = true
        webView.settings.allowFileAccess = false
        webView.settings.allowContentAccess = false
        webView.webViewClient = object : WebViewClient() {
            override fun shouldOverrideUrlLoading(view: WebView, request: WebResourceRequest): Boolean {
                if (!request.isForMainFrame) return false
                // Links leave the player. If they open the YouTube app, the session blocks it as usual.
                if (request.hasGesture()) openOutside(request.url)
                return true
            }

            override fun onRenderProcessGone(view: WebView, detail: RenderProcessGoneDetail): Boolean {
                // Android can end the player to free memory. Without this it would take the app with it.
                finish()
                return true
            }
        }
        webView.webChromeClient = object : WebChromeClient() {
            override fun onShowCustomView(view: View, callback: CustomViewCallback) {
                fullscreenCallback = callback
                fullscreenHolder.addView(view)
                fullscreenHolder.visibility = View.VISIBLE
                requestedOrientation = ActivityInfo.SCREEN_ORIENTATION_SENSOR_LANDSCAPE
                @Suppress("DEPRECATION")
                window.decorView.systemUiVisibility = View.SYSTEM_UI_FLAG_FULLSCREEN or
                    View.SYSTEM_UI_FLAG_HIDE_NAVIGATION or View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY
            }

            override fun onHideCustomView() = leaveFullscreen()
        }

        val source = if (intent.getBooleanExtra(EXTRA_IS_PLAYLIST, false)) {
            "videoseries?list=$id&playsinline=1"
        } else {
            "$id?playsinline=1&rel=0"
        }
        // YouTube asks apps to identify themselves with their app id as the page address.
        val appUrl = "https://$packageName"
        webView.loadDataWithBaseURL(
            appUrl,
            """
            <!doctype html><html><head><meta name="viewport" content="width=device-width,initial-scale=1">
            <meta name="referrer" content="strict-origin-when-cross-origin">
            <style>html,body{margin:0;height:100%;background:#000}iframe{border:0;width:100%;height:100%}</style>
            </head><body><iframe src="https://www.youtube.com/embed/$source&origin=$appUrl"
            referrerpolicy="strict-origin-when-cross-origin"
            allow="encrypted-media; fullscreen; picture-in-picture" allowfullscreen></iframe></body></html>
            """.trimIndent(),
            "text/html", "utf-8", null
        )
    }

    private fun openOutside(uri: Uri) {
        try {
            startActivity(Intent(Intent.ACTION_VIEW, uri))
        } catch (_: Exception) {
            // No app can open it.
        }
    }

    private fun leaveFullscreen() {
        fullscreenHolder.removeAllViews()
        fullscreenHolder.visibility = View.GONE
        fullscreenCallback?.onCustomViewHidden()
        fullscreenCallback = null
        requestedOrientation = ActivityInfo.SCREEN_ORIENTATION_UNSPECIFIED
        @Suppress("DEPRECATION")
        window.decorView.systemUiVisibility = View.SYSTEM_UI_FLAG_VISIBLE
    }

    override fun onResume() {
        super.onResume()
        if (::webView.isInitialized) {
            webView.onResume()
            handler.post(tick)
        }
    }

    override fun onPause() {
        handler.removeCallbacks(tick)
        if (::webView.isInitialized) webView.onPause()
        super.onPause()
    }

    override fun onDestroy() {
        if (::webView.isInitialized) webView.destroy()
        super.onDestroy()
    }

    @Deprecated("Deprecated in Java")
    override fun onBackPressed() {
        if (fullscreenCallback != null) leaveFullscreen() else finish()
    }
}
