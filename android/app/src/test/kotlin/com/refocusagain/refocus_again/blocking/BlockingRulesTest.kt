package com.refocusagain.refocus_again.blocking

import com.refocusagain.refocus_again.apps.AppGroups
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class BlockingRulesTest {
    @Test
    fun paymentBankingAndPhoneAppsAreEssential() {
        listOf(
            "com.google.android.apps.nbu.paisa.user", "com.phonepe.app", "net.one97.paytm",
            "in.org.npci.upiapp", "com.sbi.upi", "com.someregional.bank.mobile",
            "com.google.android.dialer", "com.android.systemui", "IN.AMAZON.mShop.android.shopping"
        ).forEach { assertTrue(it, EssentialApps.isEssentialByName(it)) }
    }

    @Test
    fun distractingAppsAreNotEssential() {
        listOf("com.instagram.android", "com.google.android.youtube", "com.cupid.dating", "com.whatsapp")
            .forEach { assertFalse(it, EssentialApps.isEssentialByName(it)) }
    }

    @Test
    fun trackerKeepsNewestAppWhenOldEventsRepeat() {
        val state = ForegroundState()
        state.onAppResumed("com.instagram.android", 100)
        state.onAppResumed("com.google.android.apps.nbu.paisa.user", 200)
        state.onAppResumed("com.instagram.android", 100)
        assertEquals("com.google.android.apps.nbu.paisa.user", state.packageName)
    }

    @Test
    fun trackerRecoversWhenClockGoesBack() {
        val state = ForegroundState()
        state.onAppResumed("a", 1_000_000)
        state.resetIfClockWentBack(500_000)
        state.onAppResumed("b", 500_001)
        assertEquals("b", state.packageName)
    }

    @Test
    fun lockedModeHasNoBreaksAndOthersRunOut() {
        assertEquals(0, BreakPolicy.breaksLeft(2, 0))
        assertEquals(2, BreakPolicy.breaksLeft(0, 0))
        assertEquals(1, BreakPolicy.breaksLeft(1, 1))
        assertEquals(0, BreakPolicy.breaksLeft(1, 5))
    }

    @Test
    fun breakCoversOnlyOneAppAndExpires() {
        val now = 1_000_000L
        val until = now + BreakPolicy.BREAK_DURATION_MS
        assertTrue(BreakPolicy.isOnBreak("com.a", "com.a", until, now))
        assertFalse(BreakPolicy.isOnBreak("com.b", "com.a", until, now))
        assertFalse(BreakPolicy.isOnBreak("com.a", "com.a", until, until))
        // Setting the clock back must not stretch a break.
        assertFalse(BreakPolicy.isOnBreak("com.a", "com.a", until, now - 60_000))
    }

    @Test
    fun clockChangesAreNoticedAndNormalTimeIsNot() {
        assertEquals(0L, SessionClock.drift(1_000_000, 5_000, 1_600_000, 605_000))
        assertEquals(0L, SessionClock.drift(1_000_000, 5_000, 1_605_000, 605_000))
        assertEquals(43_200_000L, SessionClock.drift(1_000_000, 5_000, 44_800_000, 605_000))
        assertEquals(-3_600_000L, SessionClock.drift(10_000_000, 5_000, 6_460_000, 65_000))
    }

    @Test
    fun guardCountsOnlyTimeWithoutAccess() {
        val guard = ProtectionGuard()
        assertFalse(guard.onCheck(true, true, 0))
        assertTrue(guard.onCheck(false, true, 10_000))
        assertFalse(guard.onCheck(false, true, 15_000))
        assertFalse(guard.onCheck(true, true, 60_000))
        assertEquals(5_000L, guard.unprotectedMs)
        assertTrue(guard.onCheck(false, true, 100_000))
        guard.onCheck(false, true, 101_000)
        assertEquals(6_000L, guard.unprotectedMs)
    }

    @Test
    fun guardRemindsAgainAfterUnlockOrAWhile() {
        val guard = ProtectionGuard()
        assertTrue(guard.onCheck(false, true, 0))
        assertFalse(guard.onCheck(false, false, 1_000))
        assertTrue(guard.onCheck(false, true, 2_000))
        assertFalse(guard.onCheck(false, true, 3_000))
        assertTrue(guard.onCheck(false, true, 2_000 + ProtectionGuard.REMIND_EVERY_MS))
    }

    @Test
    fun onlyTheUninstallDialogTriggersTheReminder() {
        val installer = "com.google.android.packageinstaller"
        assertTrue(ForegroundAppTracker.isUninstallDialog(installer, "com.android.packageinstaller.UninstallerActivity"))
        assertFalse(ForegroundAppTracker.isUninstallDialog(installer, "com.android.packageinstaller.PackageInstallerActivity"))
        assertFalse(ForegroundAppTracker.isUninstallDialog("com.app", "com.app.UninstallHelp"))
        assertFalse(ForegroundAppTracker.isUninstallDialog(null, null))
    }

    @Test
    fun messengersStayOutOfTheSocialGroup() {
        val social = android.content.pm.ApplicationInfo.CATEGORY_SOCIAL
        assertEquals("youtube", AppGroups.groupOf("com.google.android.youtube", -1))
        assertEquals("social", AppGroups.groupOf("com.instagram.android", -1))
        assertEquals("social", AppGroups.groupOf("com.new.social", social))
        assertEquals("other", AppGroups.groupOf("com.whatsapp", social))
        assertEquals("games", AppGroups.groupOf("com.some.game", 0))
    }
}
