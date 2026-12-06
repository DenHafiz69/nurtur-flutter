# Nurtur — Product & Technical Specification (`SPECS.md`)

> Reference specification for building the open-source, local-first **Flutter** app (**Android** & **iOS**) with full feature, behavioral, and visual parity with Nurtur (`v0.7.5`). Licensed under **GNU GPL v3.0** (`LICENSE`).

---

## 1. Product Overview & Principles

Nurtur is an **open-source**, calm, private, zero-clutter baby & postpartum companion built with **Flutter** for tired parents operating one-handed at 3:00 a.m.

### Core Design Principles
- **Local-First & Offline by Default:** All tracking data and photos live locally on-device in **SQLite** with zero login wall and instant UI updates. The app works 100% offline and only uses the internet for opt-in features such as **cloud backup/restore** and **true-time sync (Partner View)**.
- **Open Source & Transparent:** Free and open-source software under **GPL-3.0**. Anyone can inspect, audit, self-host sync/backup targets, or contribute to the codebase.
- **The 3 a.m. Test:** Primary actions (start/switch/pause/stop nursing, log a wet/dirty diaper, start/stop sleep, quick-log a bottle) must be reachable in **1–2 taps** with large touch targets (≥ 48 dp / 44 pt) and a low-glare dark mode.
- **Honest Timers:** Active nursing and sleep timers are driven by persisted UTC start timestamps (`started_at`), never client-side tick counters. Closing the app, rebooting the phone, or switching devices never loses elapsed time.
- **Forgiving by Default:** Every delete is a **soft delete** (`deleted_at`) paired with an **Undo** toast (~8 seconds). Rapid double-taps on quick-log actions (diapers, bottles, pumps, solids) are deduplicated within a **2-second window**.
- **Adaptive Complexity:** Optional trackers stay hidden until enabled. Feeding Mode (`direct`, `hybrid`, `exclusive_pump`), Solids, and Mother's Period Tracking adapt the Home dock and Trends views automatically.
- **Private & Portable:** No ads, no third-party analytics/trackers, no external font/CDN fetches, and full local user data export (JSON, CSV, SQL, and photo ZIP archives).
- **Non-Medical Tone:** Insights and growth charts are supportive and informational (WHO reference percentiles, cycle estimates), never diagnostic.

---

## 2. Design System & Visual Identity

### Color Palettes

Nurtur uses two themes: **Day** (warm cream & pastel) and **Night** (warm plum twilight — lifted surfaces, no pure `#000000`, warm amber timer accents). Support `System / Auto`, `Day`, and `Night`.

| Token | Day (Light) | Night (Dark) | Usage |
| :--- | :--- | :--- | :--- |
| `bg` | `#FFF8F0` | `#1A1621` | App canvas (with subtle 24px dot pattern `bg-dots`) |
| `bg-dots` | `#F2E3D3` | `#26202E` | Subtle background dot texture |
| `surface` | `#FFFFFF` | `#2A2334` | Cards, sheets, tab bar |
| `surface-soft` | `#FFF0E4` | `#342C40` | Secondary pills, input fills, inset chips |
| `ink` | `#3D3547` | `#F5EEE9` | Primary text |
| `ink-soft` | `#71697C` | `#C0B5CB` | Secondary labels, timestamps |
| `ink-soft-strong` | `#5E5668` | `#D5CBE0` | Stronger muted copy |
| `coral` | `#B94A3F` | `#FF9F87` | Primary CTA, active accents, nursing/period highlights |
| `coral-soft` | `#F8B8AA` | `#74453C` | Soft coral fills, mascot cheeks |
| `on-coral` | `#FFF9F5` | `#2B1411` | Text/icons on `coral` |
| `peach` | `#FFD9C7` | `#4A2F39` | Nursing / warm category tint |
| `butter` | `#FFE9AE` | `#57431F` | Diaper / warm highlight tint |
| `sage` | `#C8E8D2` | `#294633` | Solids / fertile window / success tint |
| `sky` | `#CBE7F0` | `#244252` | Bottle / day nap / wet diaper tint |
| `lilac` | `#E0D2F4` | `#3B3156` | Night sleep / pumping tint |
| `line` | `#EADCCF` | `#4B405C` | Hairline borders & dividers |
| `danger` | `#A83D35` | `#FF9D90` | Destructive actions & validation errors |
| `timer` | `#B94A3F` | `#FFC98F` | Running timer digits |
| `toast-bg` / `toast-fg` | `#3D3547` / `#FFF8F0` | `#FFC98F` / `#2B1411` | Feedback & Undo banners |

### Typography
- **Display / Headings / Timers:** `Fredoka` (variable weight 300–700, rounded friendly humanist). Use tabular numerals (`tabular-nums`) for all running timers and numeric tables.
- **Body / UI:** `Nunito Sans` (variable weight 200–1000). Base body 16sp/pt, line-height 1.4.
- Both fonts should be bundled offline inside the app binary (OFL licensed).

### Mascot Companion
Users choose between two 3D clay/vinyl-style mascots during onboarding or in Settings:
- **`pip`** (default): Pastel peach sprout mascot (`pip-body`, `pip-leaf`, `pip-cheek`).
- **`miko`**: Soft calico cat mascot (warm cream fur with ginger-peach and plum-charcoal calico patches).

Mascot states reflect live baby state (awake/idle, nursing, sleeping, empty state).

---

## 3. Navigation & Information Architecture

### Bottom Navigation Bar
5 destinations plus a centered floating/prominent **Quick Log (`+`)** action button:
1. **Home** — Live status, active timers, and quick logging.
2. **Album** — Private photo journal grouped by day.
3. **Quick Log (`+`)** — Opens the unified Quick Log drawer/sheet (Nursing, Diaper, Sleep, Bottle, Pump, Solids, Growth, Manual Entry).
4. **History** — Unified reverse-chronological baby timeline with filtering & editing.
5. **Trends** — Analytics & charts (split into **Baby's View** and **Mother's View** when period tracking is enabled).
6. **Settings** — Baby profile, feeding mode & trackers, preferences, backup & partner sync, exports.

*(On compact mobile widths, Quick Log `+` sits centrally in the bottom bar or as a FAB depending on platform conventions, while preserving 1-tap access to all 5 tabs.)*

### Modal & Sheet Pattern
All creation and edit forms open in a **bottom sheet** (draggable dismiss handle, keyboard-avoiding, inline field validation errors, Cancel + Save actions, and Delete button when editing).

---

## 4. Feature Specifications

### 4.1 Onboarding & Optional Sync
- **No Account Required (Local-First):** Users can start using Nurtur immediately with no sign-up, login, or internet connection. All data is initialized in a local SQLite database on the device.
- **Mandatory One-Time Baby Profile (`/welcome`):** Before entering the main app, a new user sets:
  - **Baby Name** (required, max 40 chars)
  - **Birth Date** (`YYYY-MM-DD`, required, not in the future, within the last 5 years; **immutable** after onboarding)
  - **Gender** (`girl` | `boy`, required — used for WHO growth percentile curves; **immutable** after onboarding)
  - **Mascot** (`pip` | `miko`, default `pip`; editable later)
- **Optional Restore / Join Partner:** Onboarding offers a subtle secondary link to restore from an existing backup or join a partner's household via **Partner View** sync (can also be configured anytime later in Settings).
- **Demo Mode (optional):** Sandboxed preview session with seeded sample data and a "Reset / Exit demo" banner.

---

### 4.2 Home Dashboard
Displays at-a-glance state and 1-tap logging:
1. **Header:** Baby name, live formatted age (e.g., *"3 months, 12 days"*), mascot illustration, and Day/Night theme toggle.
2. **Status Strip (3 cards):**
   - **Feed:** Active timer (elapsed + current side) OR time since last feed + last side reminder (*"Start on Right next"*).
   - **Diaper:** Time since last wet and last dirty diaper.
   - **Sleep:** Active sleep elapsed OR current **wake window** since last wake + today's total sleep split (night vs day naps).
3. **Primary Nursing Timer Card** (shown in `direct` and `hybrid` feeding modes):
   - Idle state: Two large buttons — **Left** and **Right** — with a subtle indicator on the recommended next side (opposite of `last_side`).
   - Active state: Live ticking total + per-side totals, **Switch Side** button, **Pause / Resume** button, and **Done (Stop)** button.
   - **Feed Alert Ping:** When a single continuous segment reaches the user's configured `feed_alert_minutes` (default `10`, `0` = off, max `120`), fire a gentle chime/haptic/local notification reminding the parent to check or switch sides.
4. **Quick Log Row(s):**
   - **Diapers:** 1-tap **Wet**, **Dirty**, **Both**, plus a sheet option for stool color/consistency/notes/backdating.
   - **Sleep Pill:** 1-tap **Start Sleep** / **Wake Up** toggle + sheet for manual past sleep entry.
   - **Adaptive Intake Rows:**
     - When Feeding Mode is `hybrid` or `exclusive_pump`: **Bottle** quick presets (`60 ml`, `90 ml`, `120 ml` — or `2 oz`, `3 oz`, `4 oz` when unit is `oz`) + custom Bottle sheet, and **Pump** button.
     - When `track_solids` is enabled: **Solids** button.
5. **Today's Timeline Preview:** Compact list of today's logged baby events with tap-to-edit.

---

### 4.3 Domain Rules & Validation

#### A. Nursing Feeds (`feeds` + `feed_segments`)
- A feed consists of 1+ ordered **segments** (`left` or `right`).
- **Concurrency:** Only **one** active feed (`ended_at IS NULL`) may exist per local profile/household at any time.
- **State Machine:**
  - `Start(side)` → creates `feed` + first open `segment(side)`.
  - `Switch(otherSide)` → closes open segment at `now`, opens new segment on `otherSide`, updates `last_side`. Rejects switching to the same active side.
  - `Pause()` → closes open segment at `now`, leaves `feed.ended_at = NULL` (active & paused).
  - `Resume(side)` → opens a new segment at `now` on `side` (defaults to `last_side`).
  - `Stop()` → closes any open segment at `now`, sets `feed.ended_at = now`.
- **Manual / Edit Feed:** User can edit `started_at`, `ended_at`, `left_minutes`, `right_minutes`, `last_side`, and `notes`.
  - `started_at` cannot be in the future; `ended_at` must be after `started_at`.
  - Submitted `left + right` duration must fit within `(ended_at - started_at) + 60s` (`WindowTolerance`).
  - Editing replaces segments cleanly with normalized left/right segments.

#### B. Diapers (`diapers`)
- **Kinds:** `wet`, `dirty`, `both` (`both` counts toward both wet and dirty totals/last-seen).
- **Optional Stool Details:**
  - `color`: `""` | `yellow` | `mustard` | `green` | `dark`
  - `consistency`: `""` | `seedy` | `liquid` | `hard`
- **Notes:** Optional, max 500 chars.
- **Deduplication:** Rapid taps of the same kind within 2 seconds return the existing row instead of duplicating.

#### C. Sleep (`sleeps`)
- **Concurrency:** Only **one** active sleep (`ended_at IS NULL`) per local profile/household.
- **No Overlaps:** New or edited sleep sessions cannot overlap any other live sleep session (`aStart < bEnd && bStart < aEnd`).
- **Validation:** `started_at` and `ended_at` cannot be > 1 minute in the future; `ended_at > started_at`; notes max 500 chars.
- **Day / Night Split:** Determined by user's configured `night_start` (default `19:00`) and `night_end` (default `07:00`) in local time. A sleep spanning midnight or a boundary is split proportionally across local day/night intervals.
- **Wake Window:** `now - lastEndedSleep.ended_at` (when no sleep is currently active).

#### D. Bottles (`bottles`)
- **Fields:** `logged_at`, `milk_type` (`breast_milk` | `formula`), `amount_ml` (stored as integer mL, `1..1000`), `notes` (max 500 chars).
- **Units:** Converted at the UI layer when `volume_unit == "oz"` (`1 oz = 29.5735 ml`, displayed to 1 decimal place).
- **Deduplication:** 2-second duplicate window.

#### E. Pumping (`pumps`)
- **Fields:** `logged_at`, `side` (`left` | `right` | `both`), `amount_ml` (`0..1000`), `duration_minutes` (`0..180`), `notes` (max 500 chars).
- **Validation:** At least one of `amount_ml > 0` or `duration_minutes > 0` is required.

#### F. Solids (`solids`)
- **Fields:** `logged_at`, `food` (required, max 120 chars), `portion` (`""` | `taste` | `some` | `most`), `reaction` (`""` | `none` | `mild` | `allergic`), `notes` (max 500 chars).

#### G. Growth Measurements (`growth`)
- **Fields:** `logged_at` (up to +24h slack), `weight_g` (`0..100000` g), `height_mm` (`0..2500` mm), `head_mm` (`0..1000` mm), `notes` (max 500 chars).
- **Validation:** At least one of weight, height, or head circumference must be > 0.
- **Units:** Stored in metric integers (`g`, `mm`). Displayed/entered as `kg`/`cm` (`metric`) or `lb`/`in` (`imperial`, `1 lb = 453.59237 g`, `1 in = 25.4 mm`).

#### H. Mother's Period Tracking (`periods`)
- **Opt-in:** Controlled by `track_periods` setting (default off).
- **Timezone-Safe Dates:** `start_date` and `end_date` are stored as local calendar strings (`YYYY-MM-DD`), never UTC timestamps, so dates never shift across timezones or DST.
- **Concurrency & Overlaps:** Only one active period (`end_date == ""`) at a time; periods cannot overlap on any calendar day.
- **Validation:** Neither date may be in the future; `end_date >= start_date`; max single period duration **60 days**; notes max 500 chars.
- **Separation:** Periods are **never** shown in Baby's History timeline; they live exclusively in Trends → Mother's View.

---

### 4.4 History (Unified Timeline)
- Reverse-chronological feed of all baby events (`feed`, `diaper`, `sleep`, `bottle`, `pump`, `solid`, `growth`) grouped by **local calendar day** (*Today*, *Yesterday*, or formatted date).
- **Filters:** Filter by event kind (All, Feeds, Diapers, Sleep, Bottles, Pumps, Solids, Growth).
- **Pagination:** Cursor-based infinite scroll / "Load earlier days" by timestamp cursor (`before`).
- **Actions:** Tap any row to open its Edit bottom sheet; delete triggers soft-delete + 8-second Undo toast.

---

### 4.5 Trends (Insights & Analytics)

- **Range Selector:** `7d` (default), `14d`, `30d`.
- **View Switcher:** When `track_periods` is enabled, a segmented control switches between **Baby's View** and **Mother's View**. When disabled, only Baby's View is shown.

#### Baby's View
1. **Sleep Summary & Stacked Daily Bar Chart:**
   - KPI cards: Avg total sleep/day (with night vs day breakdown), Longest night stretch, Avg wake window.
   - Stacked bars per day (`lilac` = night sleep, `sky` = day naps) with dashed average reference line.
2. **24-Hour Pattern Strip:**
   - One horizontal 00:00–24:00 bar per day in range, plotting exact sleep blocks (`lilac` night / `sky` nap) and feed/bottle event dots (`coral`) at their true local clock positions.
3. **Milk & Feeding Trends:**
   - Daily nursing minutes and/or bottle volume (`breast_milk` vs `formula`) depending on `feeding_mode`.
   - **Left / Right Nursing Balance Bar:** Proportional pill bar showing L% vs R% across the selected window.
4. **Diaper Summary:** Daily wet / dirty / both counts and daily averages.
5. **Solids Summary** (when `track_solids` is enabled): Recent foods, counts, and any flagged reactions (`mild` / `allergic`).
6. **Growth Curves (WHO Child Growth Standards):**
   - Metric switcher: **Weight**, **Height / Length**, **Head Circumference**.
   - Plots baby's measurements against bundled WHO 0–24 month (and 2–5 yr) sex-specific percentile bands (`P3`, `P15`, `P50`, `P85`, `P97`), plus latest measurement + computed percentile.

#### Mother's View (when `track_periods` is enabled)
1. **Monthly Cycle Calendar:**
   - Month-by-month grid (Mon–Sun) with Prev/Next month navigation.
   - Color-coded day states:
     - **Logged Period Days** (coral/red fill)
     - **Predicted Next Period** (soft coral outline/tint)
     - **Fertile Window** (sage/green tint — 5 days before estimated ovulation through ovulation day)
     - **Estimated Ovulation Day** (highlighted dot/ring — ~14 days before predicted next period start)
   - Legend underneath the calendar.
2. **Cycle & Period Summary Card:**
   - One-tap **Start period today** / **End period today** CTA, plus **Log past period** sheet.
   - KPIs: Current cycle day, average period length, average cycle length (computed from logged start-to-start intervals, falling back to 28 days when < 2 cycles logged).
   - Recent logged periods list (tap to edit/delete).
3. **Pumping & Supply Card** (when pumping/nursing active):
   - Daily pumping output (mL/oz) and/or daily nursing duration with subtle coral markers on period days so mothers can observe supply dips across their cycle.

---

### 4.6 Photo Album
A private, local-first chronological baby photo journal:
- **Layout:** Photos grouped by local capture day (`taken_at`) in a responsive multi-column thumbnail grid, showing capture time, favorite star badge, and first hashtag (`#tag +N` when multiple tags are attached).
- **Filtering:** Filter chips for **All**, **Favorites**, and every distinct **#hashtag** used across the album.
- **Calendar Date Picker:** Telegram-style monthly calendar modal where each day that has photos displays a circular photo thumbnail glimpse behind the day number; tapping a day jumps directly to that day in the album.
- **Local Capture & Storage Pipeline:**
  - Users can take a photo via camera or pick multiple photos from their library (up to **60** queued, processed in background isolates with **2** concurrent workers so the UI stays smooth).
  - Before saving to local app storage (and queueing for optional backup / Partner View sync), the app:
    1. Reads EXIF metadata (capture timestamp `DateTimeOriginal` + offset, orientation, and **GPS IFD `0x8825`** latitude/longitude).
    2. Applies EXIF orientation, resizes to max **2560px** long edge (full display copy, quality ~0.82) and **480px** long edge (thumbnail, quality ~0.78), and re-encodes as **WebP** (JPEG fallback) in the app's private local directory. Camera originals are never copied or uploaded.
    3. Generates a 128-bit hex/UUID `upload_id` for idempotent sync/backup retries.
  - **Photo Details Sheet:** Before saving, user can add:
    - **Caption** (optional, max 280 chars)
    - **Hashtags** (optional, up to **8 tags** per photo, max **32 chars** each, max **200 chars** total; space- or comma-separated; normalized to `#lowercase-kebab`; toggleable preset chips from previously used tags)
    - **Location** (optional, max 250 chars):
      - Auto-populated with `lat, lng` from photo EXIF GPS for single-photo imports (respects user clearing it); multi-photo imports fall back to each photo's EXIF GPS if left blank.
      - Manual entry supports: Google Maps URLs (`!3d!4d`, `@lat,lng`, `?q=lat,lng`, `/maps/place/<Name>/...`, `maps.app.goo.gl/...`), raw GPS coordinates (`lat, lng`), `"Place Name (lat, lng)"`, or plain place names. Non-Google URLs are rejected.
- **Full-Screen Photo Viewer:**
  - Swipe left/right (or prev/next arrows) with neighbor prefetching.
  - Header shows formatted date/time, baby's age at capture time, same-day recap (*e.g., "6 feeds · 11h sleep"*), hashtags, and a **clickable Location pin** that opens the coordinates/place in Google Maps (or Apple Maps on iOS).
  - Footer actions: **Favorite** toggle, **Save/Export to Gallery**, **Edit details** (date/time, caption, hashtags, location, favorite), and **Delete** (soft delete + Undo; purged from local storage—and remote backup/sync if enabled—after 30 days).

---

### 4.7 Settings & Data Export
- **Baby Profile:** Editable Baby Name; read-only Birth Date & Gender.
- **Mascot:** `pip` or `miko`.
- **Appearance:** Theme (`Day`, `Night`, `System`).
- **Night Window:** Start time (default `19:00`) and End time (default `07:00`).
- **Feed Alert:** Minutes per nursing side before gentle ping (`0`–`120`, default `10`).
- **Feeding Mode & Trackers:**
  - Feeding Mode: `direct` (Direct nursing), `hybrid` (Nursing + bottles & pumping), `exclusive_pump` (Bottles & pumping).
  - Volume Unit: `ml` or `oz`.
  - Growth Unit: `metric` (kg/cm) or `imperial` (lb/in).
  - Toggles: **Solid foods** (`track_solids`), **Period tracking** (`track_periods`).
- **Backup & Partner Sync (Optional / Opt-In):**
  - **Cloud Backup & Restore:** Configure optional automatic or manual backups of the local SQLite database and album photos (e.g., iCloud, Google Drive, or self-hosted storage), plus one-tap restore.
  - **Partner View (True-Time Sync):** Pair a partner's device to share live status, active timers, logs, and album photos in real time over the internet, while continuing to work seamlessly offline.
- **Local Exports (100% Offline):**
  - **JSON** (`nurtur-YYYY-MM-DD.json`): Complete structured export of all tables & settings.
  - **CSV** (`nurtur-YYYY-MM-DD.csv`): Flat spreadsheet of feeds, diapers, sleeps, bottles, pumps, solids, growth.
  - **SQL** (`nurtur-YYYY-MM-DD.sql`): Full replayable SQLite dump with schema migrations.
  - **Photos ZIP** (`nurtur-photos-YYYY-MM-DD[-part-N-of-M].zip`): Uncompressed (`Store`) ZIP archives partitioned strictly under **100 MB** per part.
- **About & Open Source License:** App version, What's New changelog (shown once per version update), source repository link, and **GPL-3.0** license notice.

---

## 5. Canonical Data Model (Local SQLite)

All timestamps (except `periods.start_date`/`end_date` and `baby_birth_date`) are stored as **UTC RFC3339/ISO-8601 strings**. All domain tables include `account_id INTEGER NOT NULL DEFAULT 0` (kept at `0` for standalone local-first usage and used for schema compatibility with exports/sync) and `deleted_at TEXT` for soft deletes. When sync is enabled, tables may also track `updated_at` and client-generated UUIDs (`sync_id` / `upload_id`) for idempotent replication and conflict resolution.

| Table | Key Columns | Notes |
| :--- | :--- | :--- |
| `accounts` | `id`, `username` (unique), `password_hash`, `created_at`, `deleted_at` | Optional; unused in local-only mode, populated if linking a sync/backup household account |
| `settings` | `account_id`, `key`, `value` | Composite PK `(account_id, key)` |
| `feeds` | `id`, `account_id`, `started_at`, `ended_at`, `last_side`, `notes`, `created_at`, `deleted_at` | `ended_at IS NULL` = active |
| `feed_segments` | `id`, `account_id`, `feed_id`, `side`, `started_at`, `ended_at` | FK → `feeds(id)` |
| `diapers` | `id`, `account_id`, `logged_at`, `type`, `color`, `consistency`, `notes`, `created_at`, `deleted_at` | `type` ∈ `wet\|dirty\|both` |
| `sleeps` | `id`, `account_id`, `started_at`, `ended_at`, `notes`, `created_at`, `deleted_at` | No overlapping live rows |
| `bottles` | `id`, `account_id`, `logged_at`, `milk_type`, `amount_ml`, `notes`, `created_at`, `deleted_at` | `amount_ml` integer mL |
| `pumps` | `id`, `account_id`, `logged_at`, `side`, `amount_ml`, `duration_minutes`, `notes`, `created_at`, `deleted_at` | `side` ∈ `left\|right\|both` |
| `solids` | `id`, `account_id`, `logged_at`, `food`, `portion`, `reaction`, `notes`, `created_at`, `deleted_at` | |
| `growth` | `id`, `account_id`, `logged_at`, `weight_g`, `height_mm`, `head_mm`, `notes`, `created_at`, `deleted_at` | Metric integers |
| `periods` | `id`, `account_id`, `start_date`, `end_date`, `notes`, `created_at`, `deleted_at` | Local `YYYY-MM-DD` strings |
| `album_photos` | `id`, `account_id`, `upload_id`, `taken_at`, `taken_at_source`, `caption`, `favorite`, `tag`, `location_name`, `location_lat`, `location_lng`, `width`, `height`, `bytes`, `thumb_bytes`, `content_type`, `full_key`, `thumb_key`, `created_at`, `deleted_at` | Unique `(account_id, upload_id)`; `full_key`/`thumb_key` resolve to local app files (and remote keys when synced) |

### Settings Keys
`baby_name`, `baby_birth_date`, `baby_gender`, `mascot`, `night_start`, `night_end`, `feed_alert_minutes`, `feeding_mode`, `track_bottles`, `track_pumps`, `track_solids`, `track_periods`, `volume_unit`, `growth_unit`, `last_seen_version`.

---

## 6. Flutter Local-First Architecture & Optional Sync

Nurtur is built as a single-codebase **Flutter** (Dart) application targeting **Android** and **iOS**, distributed as **open-source software (GPL-3.0)**.

1. **Local-First SQLite Engine (Single Source of Truth):**
   - Use **SQLite** locally (e.g., `drift` with `sqlite3_flutter_libs` or `sqflite`) adhering to the schema in Section 5.
   - All reads, writes, timer state transitions, analytics queries, and exports execute directly against the local SQLite database with zero network dependency and instant UI updates.
   - Heavy work (photo resizing/WebP encoding, EXIF parsing, ZIP export generation) runs in Dart background isolates so scrolling and timers remain 60/120 fps.
2. **Strict Offline-First Network Policy:**
   - The core app **never** requires internet access and makes **zero** background network requests unless the user explicitly enables an online feature.
   - Internet connectivity is used **only** for opt-in capabilities:
     - **Cloud Backup & Restore:** Periodic or on-demand backup of the local SQLite snapshot and compressed album assets to user-selected cloud storage (e.g., Google Drive, iCloud Drive, or a self-hosted/S3-compatible endpoint).
     - **True-Time Sync (Partner View):** Real-time multi-device sync between co-parents/caregivers so both devices see live nursing/sleep timers, newly logged diapers/feeds, and album additions within seconds.
       - Built on a local-first outbox/sync queue: mutations commit to local SQLite first, then push when online and receive live updates via WebSocket/SSE or real-time sync channel.
       - Uses client-generated UUIDs (such as `album_photos.upload_id`) for idempotent retries and `updated_at` / `deleted_at` tombstones for last-write-wins convergence.
       - For single-active timers (`feeds`, `sleeps`), resolve concurrent conflicts by preferring the latest `started_at` and surfacing a clear conflict banner before auto-closing a stale open session.
3. **Open-Source & Self-Hostable Ecosystem:**
   - Because Nurtur is open source (**GPL-3.0**), sync protocols and export formats remain open, documented, and compatible with self-hosted Nurtur backends (e.g., exposing `/api/v1/...` JSON endpoints alongside the Nurtur data model).

---

## 7. Flutter & Platform-Specific Enhancements

Features that elevate the mobile experience on Android and iOS via Flutter plugins and lightweight native platform channels while staying true to Nurtur's calm philosophy:
- **Lock Screen & Live Timers:**
  - **iOS:** ActivityKit **Live Activities** & Dynamic Island (via a small Swift widget extension bridged to Flutter) for active nursing (showing side + elapsed + Pause/Switch intents) and active sleep timers.
  - **Android:** Ongoing **Chronometer Notification** (via Kotlin/Android notification service bridged to Flutter) with quick action buttons (`Switch Side`, `Pause`, `Stop` / `Wake Up`).
- **Feed Alert Notifications:** Schedule a local notification (`flutter_local_notifications`) at `segment.started_at + feed_alert_minutes` whenever a nursing segment starts/resumes; cancel it automatically on switch, pause, or stop.
- **Haptics:** Soft tactile feedback (`HapticFeedback`) on timer start/switch/stop, diaper quick-log, and favorite toggle.
- **Native Photo Picker & EXIF:**
  - Use Flutter's native photo picker bridge (`image_picker` / `photo_manager`, backed by `PHPickerViewController` on iOS and `PickMultipleVisualMedia` on Android) without requiring broad photo library permissions, paired with EXIF parsing for capture date, orientation, and GPS coordinates.
- **Home Screen Widgets:** Small/medium widgets (via `home_widget` + native WidgetKit on iOS and Glance/AppWidget on Android) reading from shared local storage to show the Status Strip (last feed + next side, last diaper, wake window / active sleep) with deep links to quick-log actions.
- **Accessibility:** Full Flutter `MediaQuery` text scaling (Dynamic Type / Font Scale), `Semantics` labels for VoiceOver and TalkBack on all icon buttons and custom-painted charts, and `MediaQuery.disableAnimations` (`prefers-reduced-motion`) parity.

---

## 8. Implementation Roadmap (Phases 1–5)

### Phase 1: Foundation, Design System & Local SQLite Core
**Goal:** Bootable Flutter app with Nurtur's visual identity, local SQLite database, navigation shell, and zero-login onboarding.

- **Project Scaffold & Architecture:** Layered Flutter architecture (`ui/`, `domain/`, `data/`), static analysis (`analysis_options.yaml`), and unit/widget test setup.
- **Design System & Assets:** Day & Night `ThemeData` extensions matching Section 2, subtle 24px dot-grid canvas (`bg-dots`), bundled offline OFL fonts (`Fredoka`, `Nunito Sans`), and 3D mascot assets for **Pip** (`pip`) and **Miko** (`miko`).
- **Local SQLite Database:** All tables from Section 5 (`account_id = 0`, UTC RFC3339 timestamps, `deleted_at` soft-delete columns) + migration scaffolding.
- **Navigation & Onboarding:** `go_router` 5-tab bottom navigation shell + floating Quick Log (`+`) FAB, mandatory local-first Onboarding (`/welcome`), and optional Demo Mode.

### Phase 2: 3 a.m. Core Tracking, Home Dashboard & Unified History
**Goal:** Complete daily tracking loop reachable in 1–2 taps with honest UTC timers and forgiving undo.

- **Domain Services & Validation:** Nursing state machine (`Start`, `Switch`, `Pause`, `Resume`, `Stop`, 60s `WindowTolerance`), 2-second deduplication, strict sleep non-overlap & proportional local day/night split, mutual exclusion between active sleep and active nursing, metric/imperial & `ml`/`oz` conversions, and soft delete + 8-second Undo.
- **Home Dashboard & Quick Log (`+`):** Greeting header, last-feed pill, tall 3-card status strip (`Nursing`, `Diaper`, `Sleep`), daily Breastfeed summary card, Today's event cards with inline edit/delete, and exclusive active session Quick Log cards while nursing or sleeping.
- **Unified History:** Collapsible day-by-day summary cards expanding into timestamped entries with inline edit/delete and cursor-based pagination (`Load earlier days`).

### Phase 3: Trends, WHO Growth Curves & Mother's Period Tracking
**Goal:** Calm, non-diagnostic visual insights for both baby and mother.

- **Baby's View (`7d` / `14d` / `30d`):** Stacked daily sleep bars with dashed average line, 24-hour pattern strip, milk & feeding L/R balance bar, diaper/solids summaries, and offline sex-specific WHO Child Growth Standards (`P3`–`P97`) for Weight, Height/Length, and Head Circumference.
- **Mother's View (`periods`):** Timezone-safe `YYYY-MM-DD` storage, non-overlap & 60-day validation, Mon–Sun monthly cycle calendar (logged, predicted, fertile, ovulation), cycle KPIs (28-day fallback), and pumping/supply overlay on period days.

### Phase 4: Local-First Photo Album, Settings & Offline Data Exports
**Goal:** Private on-device photo journal, full Settings surface, and 100% offline data portability.

- **Photo Album:** Camera & multi-photo picker (up to 60 queued, 2 concurrent Dart isolates), EXIF date/orientation/GPS extraction, local resize (2560px full + 480px thumb), hashtag normalization (`#lowercase-kebab`), Google Maps/GPS location parsing, Telegram-style monthly calendar jump, full-screen swipe viewer, and 30-day local purge of soft-deleted photos.
- **Settings & Offline Exports:** Editable baby name, mascot, theme, night window, feed alert, feeding mode, units, optional trackers, What's New, GPL-3.0 notice, and 100% offline **JSON**, **CSV**, replayable **SQL**, and uncompressed **Photos ZIP** exports partitioned strictly under 100 MB per part.

### Phase 5: Optional Network Features (Backup & Partner View) & Platform Polish
**Goal:** Strictly opt-in online capabilities and native Android/iOS ergonomics with zero network calls when disabled.

- **Opt-In Cloud Backup & Restore:** Portable local JSON backup & atomic SQLite restore, plus optional upload to user-configured storage or self-hosted endpoint.
- **Opt-In True-Time Sync (Partner View):** SQLite v2 `sync_outbox` with client-generated UUID idempotency, household pairing code (`NURTUR-XXXX-XXXX`), `updated_at` / `deleted_at` tombstones, and single-active timer conflict resolution preferring the latest `started_at`.
- **Native Platform Enhancements & Polish:** `MethodChannel` bridge for Android ongoing Chronometer notifications / iOS Live Activities, Feed Alert scheduling, Home Screen Widget Status Strip snapshots, haptics, and accessibility parity.
