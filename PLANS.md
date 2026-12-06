# Nurtur (Flutter) — Implementation Plan (`PLANS.md`)

> Phased roadmap for building the open-source (**GPL-3.0**), local-first (**SQLite**) **Flutter** app for Android and iOS, aligned with [`SPECS.md`](SPECS.md).

---

## Phase 1: Foundation, Design System & Local SQLite Core

**Goal:** Bootable Flutter app with Nurtur's visual identity, local SQLite database, navigation shell, and zero-login onboarding.

### Deliverables
- **Project Scaffold & Architecture:**
  - Initialize Flutter project (Android & iOS) using a layered architecture (`ui/`, `logic/`, `data/`).
  - Configure static analysis (`analysis_options.yaml`) and CI-friendly test setup.
- **Design System & Assets:**
  - Implement **Day** (warm cream) and **Night** (warm plum twilight) `ThemeData` extensions with every color token from `SPECS.md` Section 2 plus the subtle 24px dot-grid canvas (`bg-dots`) and `System / Day / Night` switching.
  - Bundle offline OFL fonts (`Fredoka` with `tabularFigures` for timers/numbers, `Nunito Sans` for body/UI).
  - Bundle 3D mascot assets for **Pip** (`pip`) and **Miko** (`miko`, calico cat).
- **Local SQLite Database (`drift` / `sqlite3`):**
  - Implement all tables from `SPECS.md` Section 5 (`accounts`, `settings`, `feeds`, `feed_segments`, `diapers`, `sleeps`, `bottles`, `pumps`, `solids`, `growth`, `periods`, `album_photos`) with `account_id` defaulting to `0`, UTC RFC3339 timestamps, and `deleted_at` soft-delete columns.
  - Add typed DAOs/repositories and schema migration scaffolding.
- **Navigation & Onboarding:**
  - Set up `go_router` with the 5-tab bottom navigation bar (**Home**, **Album**, **History**, **Trends**, **Settings**) plus the central **Quick Log (`+`)** action.
  - Build the one-time local **Onboarding (`/welcome`)** flow (Baby Name, immutable Birth Date & Gender, Mascot picker) with no login wall, plus optional **Demo Mode** with seeded data and reset banner.

### Exit Criteria
- App launches directly into Onboarding on fresh install, persists to local SQLite, and enters the Home shell with Day/Night toggling.
- `dart analyze` passes with zero issues; unit tests cover SQLite schema creation and settings persistence.

---

## Phase 2: 3 a.m. Core Tracking, Home Dashboard & Unified History

**Goal:** Deliver the complete daily tracking loop—reachable in 1–2 taps with honest UTC timers and forgiving undo.

### Deliverables
- **Domain Services & Validation:**
  - **Nursing State Machine (`feeds` + `feed_segments`):** Single active feed invariant, `Start(side)`, `Switch(otherSide)`, `Pause()`, `Resume(side)`, `Stop()`, and manual edit normalization with 60s `WindowTolerance`.
  - **Diapers (`diapers`):** `wet` / `dirty` / `both`, optional stool color & consistency, 2-second duplicate tap deduplication.
  - **Sleep (`sleeps`):** Single active sleep invariant, strict non-overlap validation, local `night_start` / `night_end` proportional day/night split, live wake window calculation.
  - **Intake & Growth (`bottles`, `pumps`, `solids`, `growth`):** Metric/mL canonical storage with `ml`/`oz` and `metric`/`imperial` UI conversion, 2-second deduplication, and field validation.
  - **Soft Delete & Undo:** Every delete sets `deleted_at` and presents an ~8-second Undo toast that restores the row.
- **Home Dashboard:**
  - Header (baby name, live formatted age, Pip/Miko mascot reflecting live state, Day/Night toggle).
  - 3-card **Status Strip** (Feed + recommended next side, Diaper last wet/dirty, Sleep active/wake window + today's split).
  - **Primary Nursing Timer Card** (`direct` & `hybrid` modes) + local **Feed Alert** notification (`flutter_local_notifications`) scheduled at `segment.started_at + feed_alert_minutes` and auto-cancelled on switch/pause/stop.
  - 1-tap **Diaper** row, 1-tap **Sleep** pill, adaptive **Bottle/Pump/Solids** rows, and **Today's Timeline Preview**.
- **Quick Log (`+`) & Edit Bottom Sheets:**
  - Reusable draggable, keyboard-avoiding bottom sheets with inline validation for creating and editing every event type.
- **Unified History Tab:**
  - Reverse-chronological baby timeline grouped by local calendar day (*Today*, *Yesterday*, date), event-kind filter chips, cursor-based pagination (`before`), and tap-to-edit.

### Exit Criteria
- Active nursing and sleep timers survive app kill and device reboot with zero drift.
- Unit tests verify timer transitions, 2s deduplication, sleep overlap rejection, day/night boundary splits, and unit conversions; widget tests verify Home quick-logging and Undo.

---

## Phase 3: Trends, WHO Growth Curves & Mother's Period Tracking

**Goal:** Turn local SQLite history into calm, non-diagnostic visual insights for both baby and mother.

### Deliverables
- **Trends Shell:**
  - `7d` (default), `14d`, `30d` range selector.
  - Segmented **Baby's View** / **Mother's View** switcher (shown only when `track_periods` is enabled).
- **Baby's View:**
  - **Sleep Summary & Stacked Daily Bar Chart:** Avg total sleep (night vs day), longest night stretch, avg wake window, stacked bars (`lilac` / `sky`) with dashed average line.
  - **24-Hour Pattern Strip:** Horizontal `00:00–24:00` strip per day plotting exact sleep blocks and feed/bottle dots.
  - **Milk & Feeding Trends:** Daily nursing minutes and/or bottle volume (`breast_milk` vs `formula`) adapted to `feeding_mode`, plus **Left/Right Balance Bar**.
  - **Diaper & Solids Summaries:** Daily counts/averages and flagged reactions (`mild` / `allergic`).
  - **WHO Growth Curves:** Bundled offline sex-specific WHO 0–24m and 2–5y percentile bands (`P3`, `P15`, `P50`, `P85`, `P97`) for Weight, Height/Length, and Head Circumference, with latest percentile readout.
- **Mother's View (`periods`):**
  - Timezone-safe `YYYY-MM-DD` storage, single active period, no overlaps, max 60-day duration, strictly excluded from Baby's History.
  - **Monthly Cycle Calendar (Mon–Sun):** Logged period days, predicted next period, fertile window, and estimated ovulation day with legend.
  - **Cycle Summary Card:** 1-tap Start/End period today, Log past period sheet, cycle KPIs (28-day fallback when < 2 cycles), and recent periods list.
  - **Pumping & Supply Overlay:** Daily pumping output / nursing duration with period-day markers.

### Exit Criteria
- All charts render cleanly in both Day and Night themes with zero jank across 30 days of data.
- Unit tests cover WHO percentile interpolation, 24-hour bucketing across DST/midnight, and cycle/ovulation calculations.

---

## Phase 4: Local-First Photo Album, Settings & Offline Data Exports

**Goal:** Complete the private on-device photo journal, full Settings surface, and 100% offline data portability.

### Deliverables
- **Photo Album:**
  - Native camera & multi-photo picker (up to 60 queued) with **2 concurrent Dart background isolates** for EXIF extraction (`DateTimeOriginal`, orientation, GPS IFD `0x8825`), orientation fix, resize (2560px full + 480px thumb), and WebP encoding into private local app storage.
  - **Photo Details Sheet:** Caption (280 chars), up to 8 `#lowercase-kebab` hashtags with preset chips, and smart Location input (EXIF GPS auto-fill, Google Maps URL parsing, raw coordinates, or place names).
  - **Album Views:** Day-grouped responsive thumbnail grid, All / Favorites / `#hashtag` filter chips, Telegram-style monthly calendar modal with photo glimpses, and full-screen swipe viewer (date/time, baby age at capture, same-day recap, clickable Maps link, Favorite, Save to Gallery, Edit, Soft Delete + 30-day local purge).
- **Settings Screen:**
  - Baby profile (editable name; read-only birth date & gender), Mascot (`pip` / `miko`), Theme, Night Window, Feed Alert minutes, Feeding Mode, Volume & Growth units, Solids & Period toggles, What's New changelog, and Open Source / **GPL-3.0** license screen.
- **100% Offline Data Exports (Background Isolates):**
  - **JSON** (`nurtur-YYYY-MM-DD.json`)
  - **CSV** (`nurtur-YYYY-MM-DD.csv`)
  - **SQL** (`nurtur-YYYY-MM-DD.sql` replayable SQLite dump)
  - **Photos ZIP** (`nurtur-photos-YYYY-MM-DD[-part-N-of-M].zip`, `Store` compression, strictly partitioned under 100 MB per part).

### Exit Criteria
- Importing 20+ photos stays smooth at 60/120 fps and preserves EXIF dates & GPS without copying originals.
- Exported JSON, CSV, SQL, and partitioned ZIP files pass round-trip validation tests.

---

## Phase 5: Optional Network Features (Backup & Partner View) & Platform Polish

**Goal:** Add strictly opt-in online capabilities and native Android/iOS ergonomics while preserving the offline-first guarantee.

### Deliverables
- **Opt-In Cloud Backup & Restore:**
  - Zero network activity unless explicitly configured in Settings.
  - Manual and scheduled backup of the SQLite snapshot and compressed album photos to user-chosen storage (iCloud Drive, Google Drive, or self-hosted/S3-compatible endpoint), plus one-tap restore from Onboarding or Settings.
- **Opt-In True-Time Sync (Partner View):**
  - Household pairing flow and local-first outbox sync queue (mutations commit to SQLite first, push when online, receive live updates over WebSocket/SSE).
  - Client-generated UUIDs for idempotent retries, `updated_at` / `deleted_at` tombstones, and active-timer (`feeds`, `sleeps`) conflict resolution favoring latest `started_at` with a clear conflict banner.
- **Native Platform Enhancements:**
  - **iOS:** ActivityKit **Live Activities** & Dynamic Island for active nursing (side + elapsed + Pause/Switch intents) and sleep timers.
  - **Android:** Ongoing **Chronometer Notification** with `Switch Side`, `Pause`, `Stop` / `Wake Up` actions.
  - **Home Screen Widgets:** Small/medium Status Strip widgets (WidgetKit / Android Glance via `home_widget`) with deep links to quick-log actions.
- **Accessibility, Haptics & Release Readiness:**
  - Tactile `HapticFeedback` on primary actions, full Dynamic Type / font scaling audit, VoiceOver & TalkBack `Semantics` labels across buttons and charts, `MediaQuery.disableAnimations` parity, and end-to-end Flutter integration tests.

### Exit Criteria
- Offline audit confirms zero background network calls when Backup and Partner View are disabled.
- Two paired devices stay in sync in real time and reconcile cleanly after offline edits.
- Integration tests pass on both Android and iOS simulators/devices.
