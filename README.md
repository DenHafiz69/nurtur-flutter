<p align="center">
  <img src="assets/mascots/pip.jpg" alt="Pip, the Nurtur sprout mascot" width="120" style="border-radius: 28px;" />
</p>

<h1 align="center">Nurtur</h1>

<p align="center">
  <strong>Calm, open-source, local-first baby &amp; postpartum companion built with Flutter.</strong><br />
  Designed for tired parents operating one-handed at 3:00 a.m.
</p>

<p align="center">
  <a href="https://github.com/DenHafiz69/nurtur-flutter/releases" title="App Store (Coming soon)">
    <img src="https://img.shields.io/badge/App_Store-Coming_Soon-1A1621?style=for-the-badge&logo=apple&logoColor=FFF8F0" alt="Download on the App Store (Coming Soon)" />
  </a>
  &nbsp;
  <a href="https://github.com/DenHafiz69/nurtur-flutter/releases" title="Google Play (Coming soon)">
    <img src="https://img.shields.io/badge/Google_Play-Coming_Soon-B94A3F?style=for-the-badge&logo=google-play&logoColor=FFF8F0" alt="Get it on Google Play (Coming Soon)" />
  </a>
</p>

<p align="center">
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-GPL--3.0-C8E8D2?style=flat-square&labelColor=3D3547" alt="GPL-3.0 License" /></a>
  <img src="https://img.shields.io/badge/Flutter-Android_%26_iOS-CBE7F0?style=flat-square&labelColor=3D3547" alt="Flutter Android & iOS" />
  <img src="https://img.shields.io/badge/Storage-Local--First_SQLite-FFE9AE?style=flat-square&labelColor=3D3547" alt="Local-First SQLite" />
</p>

---

## Why Nurtur?

- **Local-First & Offline by Default:** Every feed, diaper, sleep session, growth measurement, and baby photo is stored locally on your device in **SQLite**. No sign-up, no login wall, no ads, and zero background telemetry.
- **Online Only When You Ask:** Internet connectivity is strictly opt-in for **Cloud Backup & Restore** and **True-Time Partner View** sync between co-parents.
- **Built for 3:00 a.m.:** One-tap Quick Log (`+`), honest UTC-backed timers that survive app restarts, warm twilight **Night** mode (no harsh `#000000` or glare), 2-second double-tap deduplication, and soft-delete with an 8-second **Undo** banner.
- **Adaptive Complexity:** Choose between **Direct nursing**, **Hybrid**, or **Exclusive pump**, and opt into **Solid foods** or **Mother's period tracking** only when you want them.
- **Meet Pip & Miko:** Pick between two cozy 3D nursery companions—**Pip** (sprout) and **Miko** (calico cat).

## Features

| Area | Highlights |
| :--- | :--- |
| **Home & Quick Log (`+`)** | Live status strip (`Nursing`, `Diaper`, `Sleep`), daily Breastfeed totals (`Total / Left / Right`), focused active session cards while nursing or sleeping, and instant 1-tap logging. |
| **History** | Collapsible day-by-day summary cards (`Today`, `Yesterday`, ...) that expand into individual timestamped entries with inline edit and soft-delete + Undo. |
| **Trends & Growth** | `7d` / `14d` / `30d` stacked sleep bars, 24-hour rhythm strips, L/R nursing balance, offline **WHO Child Growth Standards** (`P3`–`P97`), and opt-in **Mother's View** cycle calendar + supply overlay. |
| **Private Photo Album** | Local-first baby photo journal with background-isolate EXIF date/GPS extraction, 2560px/480px local copies, `#hashtags`, Telegram-style monthly calendar jump, and full-screen swipe viewer. |
| **Offline Exports** | Export everything locally with zero internet: **JSON**, **CSV**, replayable **SQL**, and uncompressed **Photos ZIP** partitioned strictly under 100 MB per part. |
| **Opt-In Sync & Backup** | Portable SQLite JSON backup/restore and a local-first outbox engine for self-hosted **Partner View** sync with active-timer conflict resolution. |

## Project Layout

```text
├── lib/                 # Flutter app (layered data / domain / ui architecture)
├── test/                # Unit & widget tests (SQLite FFI, timers, WHO curves, exports, sync)
├── assets/              # Bundled OFL fonts (Fredoka, Nunito Sans) & 3D Pip/Miko mascots
├── landing/             # Static promotional landing page
├── SPECS.md             # Full product & technical specification
├── PLANS.md             # 5-phase implementation roadmap
└── LICENSE              # GNU General Public License v3.0
```

## Getting Started

### Prerequisites
- [Flutter SDK](https://docs.flutter.dev/get-started/install) (`3.50+` / Dart `3.14+`)
- Android SDK / Xcode for mobile builds

### Run Locally

```bash
# Install dependencies
flutter pub get

# Run static analysis
flutter analyze

# Run all unit & widget tests
flutter test

# Launch on a connected device or emulator
flutter run
```

## Documentation

- Product & technical spec: [SPECS.md](SPECS.md)
- Implementation roadmap: [PLANS.md](PLANS.md)

## License

Nurtur is free and open-source software licensed under the **GNU General Public License v3.0**—see [LICENSE](LICENSE) for details.
