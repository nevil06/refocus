# AGENTS.md - Agent and AI Collaboration Guide

This document serves as the primary system specification and operational guidelines for **autonomous agents, LLM coding assistants, and automated contributors** interacting with the **Refocus** repository.

---

## 1. Project Mission & Identity

**Refocus** is a privacy-first Android focus app. It blocks distracting apps during a session, plays saved lectures while YouTube is blocked, and shows honest focus stats.

### Core Philosophy
- **Zero-Bypass Native Intervention**: App launches for blacklisted applications are intercepted at the OS level by `FocusBlockerService` through Usage Access in about half a second.
- **Safety Valve Intact**: User safety always supersedes app enforcement. The device physical gesture to unpin (holding Back + Overview) must never be compromised or disabled.
- **Local-First & Private**: Focus sessions, app blacklist settings, and streaks persist strictly on-device in local SQLite. Firebase Analytics is used solely for aggregate app download/install and feature milestone telemetry without recording PII.

---

## 2. Technology Stack & Key Layers

```text
┌──────────────────────────────────────────────────────────────┐
│                    REFOCUS DUAL ENGINE                       │
├──────────────────────────────┬───────────────────────────────┤
│         FLUTTER UI           │         KOTLIN NATIVE         │
│     (Flutter 3.x / Dart)     │       (Android SDK 26+)       │
├──────────────────────────────┼───────────────────────────────┤
│ • Riverpod 2.x State         │ • UsageStats app detection    │
│ • GoRouter Navigation        │ • NotificationListenerService │
│ • SQLite (sqflite) Storage   │ • FocusBlockerService (FG)    │
│ • Hourglass design system    │ • LockTaskMode (Pinning)      │
│ • Lexend font (bundled)      │ • BlockActivity, VideoActivity│
└──────────────────────────────┴───────────────────────────────┘
                                ▲
                                │ MethodChannel ("com.refocusagain.app/bridge")
                                ▼
```

### Directory Structure Map

- **`lib/`**: Flutter Frontend
  - `app/`: Global theme (`theme.dart`), router (`router.dart`), and navigation shell.
  - `core/`:
    - `constants/`: App-wide constants, durations, and channels.
    - `database/`: `AppDatabase` (SQLite migrations, queries for sessions and streaks).
    - `models/`: Domain models (`FocusSessionModel`, `BlockedAppModel`).
    - `services/`: `NativeBridgeService` (MethodChannel abstraction), `PermissionService`.
    - `widgets/`: Shared building blocks (`refocus_components.dart`).
  - `features/`:
    - `home/`: The four tabs (`home_shell.dart`) and the start screen.
    - `focus/`: Start sheet, sand timer, completion screen, early-exit dialog.
    - `videos/`: Saved YouTube lectures and playlists.
    - `stats/`: `stats.dart` (pure calculations, tested) and the stats screen.
    - `app_selection/`: Choosing apps to block.
    - `settings/`: Goal, permissions, appearance, name and history.
    - `onboarding/`: Welcome, name and permission steps.
- **`android/`**: Kotlin Native Services & UI
  - `blocking/ForegroundAppTracker.kt`: Finds the open app through Usage Access.
  - `blocking/EssentialApps.kt`: Apps that can never be blocked.
  - `blocking/BreakPolicy.kt`: Rules for short breaks.
  - `blocking/ProtectionGuard.kt`: Notices when Usage Access is turned off and counts that time.
  - `blocking/SessionClock.kt`: Moves the session along when the phone's clock is changed.
  - `apps/AppGroups.kt`: Sorts apps into YouTube, social, streaming and games.
  - `service/RefocusNotificationListener.kt`: Silences notifications from blacklisted apps.
  - `service/FocusBlockerService.kt`: Foreground service managing live session state.
  - `blocking/BlockController.kt`: Interception logic and debounce guard.
  - `blocking/SessionStateManager.kt`: Thread-safe shared preference state.
  - `ui/BlockActivity.kt`: Full-screen block screen, also shown when blocking is off.
  - `ui/VideoActivity.kt`: YouTube's embedded player for saved study videos.
  - `bridge/RefocusNativeBridge.kt`: MethodChannel dispatcher between Dart and Kotlin.

---

## 3. Non-Negotiable Architectural Rules for Agents

### Rule 1: Never Block Critical System Packages
Under **NO circumstance** should an agent alter `EssentialApps.kt` to allow blocking of:
- `android`, `com.android.systemui`, `com.android.settings`
- Emergency and phone dialers: `com.android.phone`, `com.google.android.dialer`, `com.samsung.android.incallui`, `com.android.emergency`
- Package installer: `com.google.android.packageinstaller`
- The Refocus package itself: `com.refocusagain.refocus_again`

This list lives in `EssentialApps.kt` and also covers payment, banking, SMS, clock, launcher and keyboard apps.

### Rule 1b: Never Add an AccessibilityService
Google Pay (India) refuses payments while a non-verified accessibility service is enabled. Refocus must not declare one, and must not draw overlay windows.

### Rule 1c: Never Prevent Uninstalling or Turning Permissions Off
Google Play forbids it, even when the user agrees ([malware policy](https://support.google.com/googleplay/android-developer/answer/9888380)). Refocus reminds instead: a notification when the uninstall dialog opens, and the "Blocking is off" screen when Usage Access is turned off. The timer keeps running, and unprotected time is left out of the focus total. Every mode, including Locked, must keep a way to end the session.

### Rule 1d: Block YouTube as a Whole App
Shorts cannot be told apart from normal videos without an AccessibilityService. Media session titles and usage events were both tested and are not reliable. Lectures play through YouTube's embedded player in `VideoActivity`. YouTube's terms forbid changing, covering or hiding parts of that player.

### Rule 2: Hourglass Design System
- **Sand means time.** Use `sand` for time and progress, and `action` green for things to tap.
- Take colours from `context.colors` and text styles from `context.text`. Every colour needs a day and a night value, and text must keep a contrast of at least 4.5 (there is a test).
- The active session is always dark, and sand fills it from the bottom as time passes.
- Lexend digits have different widths. Put a running clock in fixed-width cells, as `SandTimer` does.
- Android XML uses the same colours in `values/colors.xml` and `values-night/colors.xml`.

### Rule 3: Dynamic Epoch Timestamp Math
Focus sessions **must always calculate elapsed and remaining time against epoch milliseconds**:
$$\text{remainingMillis} = \text{plannedEndTime} - \text{System.currentTimeMillis}()$$
- `SessionStateManager` in Kotlin owns the end time and shifts it if the phone's clock is changed. Dart reads it back; never compute a new end time in Dart.
- Never use a raw tick accumulator ($t = t - 1$) as the primary source of truth, because Android OS battery saving and Doze mode pause timers when the screen is locked.

### Rule 4: MethodChannel Contract Integrity
The channel name is:
```text
com.refocusagain.app/bridge
```
Any changes to method names or payload signatures must be updated simultaneously in both:
1. `android/app/src/main/kotlin/.../bridge/RefocusNativeBridge.kt`
2. `lib/core/services/native_bridge_service.dart`

---

## 4. Verification Workflow for Agents

Before completing any task or proposing changes, execute this verification sequence:

1. **Static Analysis**:
   ```bash
   flutter analyze
   ```
   *Requirement*: Zero fatal errors. Maintain clean Dart idioms.

2. **Unit & Widget Tests**:
   ```bash
   flutter test
   ```
   *Requirement*: All unit tests must pass.

3. **Android Build Validation**:
   ```bash
   flutter build apk --debug
   ```
   *Requirement*: Successful compilation of both Kotlin and Dart sources, R8/Proguard compatibility, and Android resource linkage.

---

## 5. Quick Code Pointer Reference

| Component / Goal | File Link |
| :--- | :--- |
| Colours, type and shapes | [`lib/app/theme.dart`](lib/app/theme.dart) |
| Shared components | [`lib/core/widgets/refocus_components.dart`](lib/core/widgets/refocus_components.dart) |
| Native MethodChannel Bridge (Dart) | [`lib/core/services/native_bridge_service.dart`](lib/core/services/native_bridge_service.dart) |
| Native MethodChannel Bridge (Kotlin) | [`android/.../bridge/RefocusNativeBridge.kt`](android/app/src/main/kotlin/com/refocusagain/refocus_again/bridge/RefocusNativeBridge.kt) |
| Native Blocking Interceptor | [`android/.../blocking/BlockController.kt`](android/app/src/main/kotlin/com/refocusagain/refocus_again/blocking/BlockController.kt) |
| Native Block Screen Layout | [`android/.../res/layout/activity_block.xml`](android/app/src/main/res/layout/activity_block.xml) |
| SQLite Database Implementation | [`lib/core/database/app_database.dart`](lib/core/database/app_database.dart) |
| Focus Session State Notifier | [`lib/features/focus/providers/focus_session_provider.dart`](lib/features/focus/providers/focus_session_provider.dart) |
