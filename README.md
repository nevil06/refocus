#  Refocus

<p align="center">
  <img src="assets/images/logo.png" alt="Refocus Logo" width="160" />
</p>

> A production-quality, privacy-first Android focus and productivity application that reliably locks distracting apps, mutes disruptive notifications, and pins your device during deep study sessions.

---

## Overview

**Refocus** is built to help students, developers, and professionals reclaim deep concentration. Unlike apps that rely purely on frontend timers, **Refocus** uses a dual-engine architecture: a calm, modern Flutter interface powered by a resilient, event-driven Kotlin native background blocking service with native screen pinning.

---

##  Features

### Sessions
- Any length from 5 minutes to 12 hours, with quick switches for YouTube, social apps, streaming and games.
- Three ways to handle stopping early: **Easy** (one confirmation), **Firm** (wait 5 seconds and type STOP) and **Locked** (no breaks, and an emergency exit that takes a minute).
- Before a session starts, one screen says what is blocked, when it ends and how to leave.
- The end time survives restarts and changes to the phone's clock.

### Blocking
- `FocusBlockerService` notices a blocked app within about half a second through Usage Access and shows the block screen. No accessibility service is used, because payment apps such as Google Pay refuse to work while one is on.
- Payment, banking, phone, SMS, clock, launcher, keyboard and system apps can never be blocked or muted (`EssentialApps.kt`).
- If Usage Access is turned off during a session, the timer keeps running, Refocus asks for it back, and that time does not count as focus.
- Notifications from blocked apps are muted during a session (optional).
- Screen pinning is optional. Android's own unpin gesture always works.
- Refocus never prevents uninstalling. It only reminds you how much time is left.

### Study videos
- Save a lecture or playlist by pasting a link or sharing it from YouTube. It plays in YouTube's own player inside Refocus, without the feed or the Shorts tab, while the YouTube app is blocked.
- Links to Shorts are refused.

### Stats
- Focus for the last seven days against your daily goal, streak, finished sessions, blocked opens and the time of day you focus most.
- Everything is calculated and stored on the phone.

---

##  Technical Architecture

```text
┌──────────────────────────────────────────────────────────────┐
│                    REFOCUS ARCHITECTURE                      │
└──────────────────────────────────────────────────────────────┘
      Flutter UI              Kotlin Native
  (Riverpod + SQLite)               │
                    ┌───────────────┼────────────────────────┐
                    ▼               ▼                        ▼
               Foreground     Notification             Screen Pinning
                 Service        Listener              (Lock Task Mode)
              (Usage Access)  (Mute Alerts)
                    │
                    ▼
              Block Controller
                    │
                    ▼
              BlockActivity
             (Native Screen)
```

| Layer | Technology | Purpose |
| :--- | :--- | :--- |
| **Frontend Framework** | **Flutter 3.x** | Navigation, UI screens, reactive state management |
| **State Management** | **Flutter Riverpod** | Reactive, compile-time safe state architecture |
| **Local Storage** | **SQLite (sqflite)** | Local persistence of sessions, history, and streak stats |
| **Native Android** | **Kotlin** | Usage Access blocker service, notification listener, lock task mode, native block screen |
| **Native Bridge** | **MethodChannel** | Type-safe communication between Flutter and Kotlin |

---

##  Getting Started

### Prerequisites
- [Flutter SDK](https://flutter.dev/docs/get-started/install) (3.24+ recommended)
- Android Studio / Android SDK (API Level 26+)
- JDK 17+

### Installation & Run

1. **Clone the repository**:
   ```bash
   git clone https://github.com/nevil06/refocus.git
   cd refocus/refocus
   ```

2. **Install Flutter dependencies**:
   ```bash
   flutter pub get
   ```

3. **Run Unit Tests**:
   ```bash
   flutter test
   ```

4. **Build and Run on Android**:
   ```bash
   flutter run
   ```

5. **Build Debug APK**:
   ```bash
   flutter build apk --debug
   ```

---

##  Android Permissions Explained

| Permission | Reason |
| :--- | :--- |
| `PACKAGE_USAGE_STATS` (Usage Access) | Required. Tells Refocus which app is open during a session. It cannot read the screen. |
| `SYSTEM_ALERT_WINDOW` (Display over other apps) | Optional. Lets the block screen come to the front. Refocus never draws overlay windows. Without it, blocked apps trigger a notification. |
| `BIND_NOTIFICATION_LISTENER_SERVICE` | Intercepts and mutes notifications and banner alerts from user-selected blocked apps during focus. |
| `FOREGROUND_SERVICE_SPECIAL_USE` | Keeps the focus session countdown alive in the background and presents an ongoing status notification. |
| `RECEIVE_BOOT_COMPLETED` | Restores active focus sessions if the device reboots during a session. |
| `INTERNET` | Loads study videos and their titles from YouTube, and sends anonymous usage counts. Blocking works offline. |
| `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS` | Prevents OEM aggressive battery managers from killing the blocker when idle. |

---

##  Product Roadmap

- [x] **Phase 1: Core Focus & Resilient App Blocking** *(Completed)*
- [x] **Phase 1.5: Locked Mode & Screen Pinning** *(Completed)*
- [ ] **Phase 2**: Pomodoro cycles, interval breaks, custom goals, and advanced study analytics.
- [ ] **Phase 3**: Study rooms, friend leaderboards, and real-time social presence.
- [ ] **Phase 4**: iOS implementation via Apple Screen Time & FamilyControls APIs.
- [ ] **Phase 5**: AI Study Coach & personalized preparation plans.
- [ ] **Phase 6**: Verified study rooms and campus/exam communities.

## Community & Contributing

We welcome contributions of all kinds! Please see the following guides:
- [Contributing Guide](CONTRIBUTING.md) - Setup, architecture, coding guidelines, and PR process.
- [Code of Conduct](CODE_OF_CONDUCT.md) - Standards and expectations for the Refocus community.
- [Agent Guide (AGENTS.md)](AGENTS.md) - Architectural guardrails and operational manual for AI/LLM assistants.
- [Security Policy](SECURITY.md) - Responsible vulnerability reporting and privacy architecture.
- [Privacy Policy & Terms of Service](PRIVACY_AND_TERMS.md) - Complete Google Play compliance and legal terms.

---

## License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.
