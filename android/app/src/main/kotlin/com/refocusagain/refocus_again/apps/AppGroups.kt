package com.refocusagain.refocus_again.apps

import android.content.pm.ApplicationInfo

/** Sorts apps into the groups that can be blocked with one switch on the start screen. */
object AppGroups {
    private val SOCIAL = setOf(
        "com.instagram.android", "com.instagram.barcelona", "com.instagram.lite", "com.snapchat.android",
        "com.reddit.frontpage", "com.zhiliaoapp.musically", "com.ss.android.ugc.trill",
        "com.facebook.katana", "com.facebook.lite", "com.twitter.android", "com.pinterest", "com.tumblr",
        "in.mohalla.sharechat", "in.mohalla.video", "com.eterno.shortvideos", "com.linkedin.android"
    )

    private val STREAMING = setOf(
        "com.netflix.mediaclient", "com.amazon.avod.thirdpartyclient", "in.startv.hotstar", "com.jio.media.ondemand",
        "com.graymatrix.did", "com.sonyliv", "com.mxtech.videoplayer.ad", "tv.twitch.android.app",
        "com.disney.disneyplus", "com.hulu.plus", "com.crunchyroll.crunchyroid", "com.mxtech.videoplayer.television"
    )

    private val YOUTUBE = setOf(
        "com.google.android.youtube", "com.google.android.apps.youtube.kids", "app.revanced.android.youtube"
    )

    /** Group an app belongs to on the start screen, or "other". */
    fun groupOf(packageName: String, androidCategory: Int): String = when {
        packageName in YOUTUBE -> "youtube"
        packageName in SOCIAL -> "social"
        packageName in STREAMING -> "streaming"
        androidCategory == ApplicationInfo.CATEGORY_GAME -> "games"
        androidCategory == ApplicationInfo.CATEGORY_SOCIAL && !isMessenger(packageName) -> "social"
        else -> "other"
    }

    // Phones file messengers under "social", but muting a whole group should not cut people off.
    private fun isMessenger(packageName: String): Boolean =
        listOf("whatsapp", "telegram", "messag", "signal", "securesms", "orca", "dialer", "contacts")
            .any { it in packageName }
}
