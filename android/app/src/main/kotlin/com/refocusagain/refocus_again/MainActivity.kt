package com.refocusagain.refocus_again

import android.content.Intent
import android.os.Bundle
import com.refocusagain.refocus_again.bridge.RefocusNativeBridge
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    companion object {
        @Volatile
        var isVisible = false
            private set
    }

    private var sharedText: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (savedInstanceState == null) rememberSharedText(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        rememberSharedText(intent)
    }

    private fun rememberSharedText(intent: Intent?) {
        if (intent?.action == Intent.ACTION_SEND) sharedText = intent.getStringExtra(Intent.EXTRA_TEXT)
    }

    /** Text shared to Refocus from another app, handed over once. */
    fun takeSharedText(): String? = sharedText.also { sharedText = null }

    override fun onStart() {
        super.onStart()
        isVisible = true
    }

    override fun onStop() {
        isVisible = false
        super.onStop()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        RefocusNativeBridge.registerWith(
            flutterEngine.dartExecutor.binaryMessenger,
            context,
            this
        )
    }
}
