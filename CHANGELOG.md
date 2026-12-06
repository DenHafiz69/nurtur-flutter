# Changelog

All notable changes to **Nurtur** are documented in this file and bundled in-app under **Settings → What's New**.

## Versioning Convention
- **Minor change:** Increment the last digit (`0.1.0` → `0.1.1`) and increment the build number (`+N`).
- **Major change:** Increment the second digit and reset the last digit to `0` (`0.1.0` → `0.2.0`) and increment the build number (`+N`).

---

## [0.1.3] - 2026-12-06

### Changed
- **Album Quick Actions:** Kept only the calendar picker at the top right of the Album screen and moved Camera and Image Picker into two circular floating action buttons at the bottom right.

### Fixed
- **Android Notification Icon & Tap-to-Open:** Replaced the solid square notification icon with a monochrome Pip sprout silhouette (`ic_stat_nurtur.xml`) and wired tapping the active timer notification to open Nurtur directly.

## [0.1.2] - 2026-12-06

### Fixed
- **Background Feed Side Alert:** Implemented native Android `AlarmManager` (`setAlarmClock`) + `FeedAlertReceiver` high-priority notification with sound, vibration, and wake-lock so feed-side alerts fire reliably even when the screen is turned off.
- **Alert Lifecycle & Permissions:** Recalculated remaining alert time on pause/resume, side switch, and live Settings updates, and added a 1-tap permission prompt in **Settings → Night window & alerts** for Android 13+/14+ notifications and exact alarms.

## [0.1.1] - 2026-12-06

### Fixed
- **Modal Sheet FAB Overlap:** Opened edit and modal bottom sheets on the root navigator so the Home `+` button no longer overlaps sheet action buttons such as `Save`.
- **Feed End Time Sync:** Automatically adjusted the `Ended` timestamp in the Edit/Log Feed sheet to match `Started + Left + Right` minutes when opening, editing, or saving.

## [0.1.0] - 2026-12-06

### Added
- **Local-First SQLite Core:** 100% offline baby & postpartum tracking with zero login wall, bundled offline `Fredoka` & `Nunito Sans` fonts, Day & Night themes, and 3D **Pip** & **Miko** (calico cat) mascots.
- **3 a.m. Home & Quick Log (`+`):** Status strip (`Nursing`, `Diaper`, `Sleep`), daily Breastfeed summary, focused exclusive active session cards while nursing or sleeping, 2-second rapid-tap deduplication, and soft delete with 8-second Undo.
- **Collapsible History:** Day-by-day summary cards expanding into timestamped entries with inline edit and delete.
- **Trends, WHO Growth Curves & Mother's View:** `7d` / `14d` / `30d` stacked sleep bars, 24-hour pattern strips, L/R nursing balance, offline WHO Child Growth Standards (`P3`–`P97`), and opt-in cycle calendar with ovulation & fertile window estimates.
- **Private On-Device Photo Album:** Camera & multi-photo import in background isolates, EXIF date/GPS extraction, hashtags, Telegram-style monthly photo calendar, and full-screen swipe viewer.
- **Offline Exports & Opt-In Sync:** Local JSON, CSV, replayable SQL, and `<100 MB` partitioned Photos ZIP exports, plus strictly opt-in Cloud Backup & True-Time Partner View sync.
- **Pip App Icon:** Bundled Pip launcher icons for Android & iOS.
