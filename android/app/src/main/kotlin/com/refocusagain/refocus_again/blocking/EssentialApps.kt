package com.refocusagain.refocus_again.blocking

import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.provider.Settings
import android.provider.Telephony
import android.telecom.TelecomManager

/**
 * Apps Refocus must never block, whatever the user selected: payments, banking, calls, SMS (OTPs),
 * the launcher, the keyboard and core system UI. Locking someone out of these is a safety problem,
 * not a focus feature.
 */
object EssentialApps {
    private val SYSTEM = setOf(
        "com.refocusagain.refocus_again",
        "android",
        "com.android.systemui",
        "com.android.settings",
        "com.android.phone",
        "com.android.dialer",
        "com.android.server.telecom",
        "com.google.android.dialer",
        "com.samsung.android.dialer",
        "com.samsung.android.incallui",
        "com.android.incallui",
        "com.android.contacts",
        "com.google.android.contacts",
        "com.android.emergency",
        "com.google.android.apps.safetyhub",
        "com.android.packageinstaller",
        "com.google.android.packageinstaller",
        "com.android.permissioncontroller",
        "com.google.android.permissioncontroller",
        "com.google.android.gms",
        "com.android.mms",
        "com.google.android.apps.messaging",
        "com.samsung.android.messaging",
        "com.android.deskclock",
        "com.google.android.deskclock",
        "com.sec.android.app.clockpackage",
        "com.google.android.apps.authenticator2",
        "com.azure.authenticator"
    )

    private val PAYMENTS = setOf(
        "com.google.android.apps.nbu.paisa.user", // Google Pay (India)
        "com.google.android.apps.walletnfcrel", // Google Wallet
        "com.phonepe.app",
        "net.one97.paytm",
        "in.org.npci.upiapp", // BHIM
        "in.amazon.mshop.android.shopping", // Amazon Pay lives in the shopping app
        "com.dreamplug.androidapp", // CRED
        "com.mobikwik_new",
        "com.freecharge.android",
        "com.naviapp",
        "money.super.payments",
        "com.samsung.android.spay",
        "com.samsung.android.spaymini",
        "com.paypal.android.p2pmobile",
        "com.csam.icici.bank.imobile",
        "com.sbi.lotusintouch", // YONO SBI
        "com.sbi.sbifreedomplus",
        "com.snapwork.hdfc",
        "com.axis.mobile",
        "com.msf.kbank.mobile",
        "com.fss.pnbpsp",
        "com.bankofbaroda.mconnect"
    )

    /** Name-only check, free of Android APIs so it can be unit tested. */
    fun isEssentialByName(packageName: String): Boolean {
        val pkg = packageName.trim().lowercase()
        if (pkg in SYSTEM || pkg in PAYMENTS) return true
        // Catches the many regional banks and UPI apps that no fixed list can cover.
        return pkg.contains("bank") || pkg.split('.', '_', '-').any { it == "upi" || it == "bhim" }
    }

    /** Apps currently filling an essential role on this particular phone. */
    fun roleHolders(context: Context): Set<String> {
        val holders = mutableSetOf<String>()
        fun add(block: () -> String?) {
            try {
                block()?.takeIf { it.isNotBlank() }?.let { holders.add(it.lowercase()) }
            } catch (_: Exception) {
                // A role that cannot be resolved must not stop the others being protected.
            }
        }
        add { (context.getSystemService(Context.TELECOM_SERVICE) as? TelecomManager)?.defaultDialerPackage }
        add { Telephony.Sms.getDefaultSmsPackage(context) }
        add {
            Settings.Secure.getString(context.contentResolver, Settings.Secure.DEFAULT_INPUT_METHOD)
                ?.substringBefore('/')
        }
        add {
            val home = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME)
            context.packageManager
                .resolveActivity(home, PackageManager.MATCH_DEFAULT_ONLY)
                ?.activityInfo?.packageName
        }
        return holders
    }

    fun isEssential(context: Context, packageName: String): Boolean =
        isEssentialByName(packageName) || packageName.trim().lowercase() in roleHolders(context)

    fun removeEssential(context: Context, packages: List<String>): List<String> {
        val roles = roleHolders(context)
        return packages.filterNot { isEssentialByName(it) || it.trim().lowercase() in roles }
    }
}
