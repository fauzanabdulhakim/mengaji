<div align="center">

# Mengaji

**An Offline-First Islamic Companion App Built with Flutter**

Read the complete 30-Juz Al-Qur'an with color-coded Tajweed, listen to multi-Qari Murottal audio, receive 30-day pre-scheduled Adhan alerts, find the Qibla direction, and navigate to nearby mosques — crafted with Clean Architecture, MVVM, and Material 3.

[![Flutter](https://img.shields.io/badge/Flutter-3.27%2B-02569B?logo=flutter&logoColor=white)](https://flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-3.13%2B-0175C2?logo=dart&logoColor=white)](https://dart.dev)
[![CI](https://github.com/fauzanabdulhakim/mengaji/actions/workflows/ci.yml/badge.svg)](https://github.com/fauzanabdulhakim/mengaji/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-22C55E.svg)](LICENSE)
[![Version](https://img.shields.io/badge/Version-1.0.5-10B981.svg)](CHANGELOG.md)
[![Google Play](https://img.shields.io/badge/Google%20Play-Mengaji-414141?logo=google-play&logoColor=white)](https://play.google.com/store/apps/details?id=com.zantech.mengaji)

[Features](#key-features) •
[Architecture](#architecture) •
[Tech Stack](#tech-stack) •
[Getting Started](#getting-started) •
[Testing](#testing--code-quality) •
[Self-Hosted Backend](#optional-self-hosted-backend-gateway) •
[Contributing](#contributing)

</div>

---

## Overview

**Mengaji** is a modern, privacy-respecting Flutter application designed to support daily Islamic worship with a fast **offline-first** experience. Built around **Clean Architecture**, **MVVM**, and **Riverpod**, it delivers crisp Uthmani Arabic typography (*Scheherazade New*), responsive phone and 7–11 inch tablet layouts, and reliable local SQLite caching so core worship tools stay accessible even without an internet connection.

---

## Key Features

### Al-Qur'an & Recitation
- **Offline-First 30-Juz Engine:** Lightweight OTA dataset installer (~1 MB ZIP) storing all 114 Surahs, 6,236 Ayahs, Indonesian translations, and color-coded Tajweed rules in local SQLite.
- **Flexible Reading Modes:** Switch seamlessly between per-Ayah view and Mushaf-inspired reading mode with adjustable Arabic font size (20–44 pt) rendered in **Scheherazade New**.
- **Multi-Qari Murottal Audio:** Stream or play Ayah-by-Ayah and full-Surah audio recitations with a persistent mini player and background audio service.
- **Bookmarks, Last Read & Share Cards:** Save favorite Ayahs, resume from your exact last-read position, get daily Ayah recommendations, and export styled Ayah image cards with deep links.
- **Smart Search ("Temukan Jawaban"):** Search across Surahs, Ayahs, translations, and curated Islamic life topics with fuzzy string matching.

### Prayer Times, Adhan & Worship Tools
- **30-Day Pre-Scheduled Adhan Alerts:** Exact alarm scheduling for Fajr, Dhuhr, Asr, Maghrib, and Isha with dedicated Subuh and regular Adhan audio playback and notification stop controls.
- **Accurate Location Support:** Automatic GPS detection or manual Indonesian city/regency selection with local offline fallback calculation (`adhan`).
- **Precision Qibla Compass:** Real-time magnetometer & GPS compass displaying the exact bearing and distance to the Kaaba along with sensor accuracy feedback.
- **Nearest Mosque Finder & Navigation:** Interactive OpenStreetMap (`flutter_map`) discovery using Geohash caching, Overpass API, and OSRM turn-by-turn routing with arrival detection and trip summary.
- **Islamic Fasting Calendar:** Hijri calendar highlighting obligatory and Sunnah fasting days (Ramadan, Monday–Thursday, Ayyamul Bidh, Arafah, Ashura, and more).
- **Digital Tasbih:** Tactile Dhikr counter with haptic feedback and customizable round targets.

### Personalization, Sync & Adaptive UI
- **Cloud Backup & Restore:** Optional encrypted-in-transit backup of bookmarks, last-read progress, and preferences to your private Google Drive `appDataFolder`, plus local backup export/import.
- **Android Home Screen Widget:** Glanceable daily reading progress and prayer schedule directly from the home screen (`home_widget`).
- **Adaptive Material 3 Design:** Light, Dark, and System themes with Android 12+ Dynamic Color and responsive layouts tailored for phones and 7–11 inch tablets.

---

## Architecture

Mengaji separates domain logic, data persistence, and UI presentation using **Clean Architecture** and **MVVM** backed by **Riverpod**:

```text
lib/
├── core/                  # Cross-cutting infrastructure & utilities
│   ├── audio/             # Adhan & Murottal audio services
│   ├── constants/         # API gateway endpoints & feature flags
│   ├── errors/            # Typed application exceptions
│   ├── location/          # GPS & permission services
│   ├── notifications/     # 30-day Adhan scheduler & local notifications
│   ├── responsive/        # WindowSizeClass & tablet layout tokens
│   ├── router/            # GoRouter configuration & deep links
│   ├── theme/             # Material 3 themes & Dynamic Color
│   └── widgets/           # Android home screen widget integration
├── domain/                # Pure Dart business layer (zero Flutter UI imports)
│   ├── entities/          # Core domain models (Surah, Ayah, Prayer, Mosque)
│   ├── repositories/      # Abstract repository contracts
│   └── usecases/          # Focused single-responsibility use cases
├── data/                  # Data access & external integrations
│   ├── datasources/       # SQLite DAOs, curated topics & remote API clients
│   ├── repositories/      # Concrete offline-first repository implementations
│   └── services/          # Dataset installer, Google Auth, Drive Backup
└── presentation/          # UI layer (MVVM)
    ├── viewmodels/        # Riverpod state notifiers & providers
    ├── views/             # Feature screens (Home, Quran, Prayer, Qibla, Mosque, etc.)
    └── widgets/           # Reusable UI components & adaptive navigation shell
```

Architecture decisions, data flows, and domain terminology are documented in:
- [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) — Layered architecture, offline-first data flows, and testing strategy
- [`docs/adr/0001-use-cases-layer-and-testing-strategy.md`](docs/adr/0001-use-cases-layer-and-testing-strategy.md) — Use Cases & TDD decision record
- [`GLOSSARY.md`](GLOSSARY.md) — Islamic domain terminology guide

---

## Tech Stack

| Layer | Technologies |
| --- | --- |
| **Framework & Language** | Flutter (3.27+), Dart (`^3.13.0`) |
| **State Management & DI** | `flutter_riverpod`, `riverpod_lint` |
| **Navigation** | `go_router` |
| **Local Storage & Caching** | `sqflite`, `shared_preferences`, `path_provider`, `archive` |
| **Networking** | `dio`, `http`, `connectivity_plus` |
| **Audio & Notifications** | `just_audio`, `audio_service`, `flutter_local_notifications`, `timezone` |
| **Maps, Location & Sensors** | `flutter_map`, `latlong2`, `geolocator`, `geocoding`, `flutter_compass`, `sensors_plus` |
| **Islamic Computation** | `adhan`, `hijri` |
| **Cloud Backup (Optional)** | `google_sign_in`, `googleapis` (Google Drive `appDataFolder`) |
| **UI & Design System** | `material_ui`, `dynamic_color`, `google_fonts`, `flutter_svg`, `shimmer`, `home_widget` |
| **Optional Gateway Backend** | Node.js, Docker (`backend/`) |

---

## Getting Started

### Prerequisites

- **Flutter SDK** `3.27` or later (Dart SDK `^3.13.0`)
- **Android Studio / Xcode / VS Code** with Flutter & Dart extensions
- **JDK 17+** for Android Gradle builds

### 1. Clone and Install Dependencies

```bash
git clone https://github.com/fauzanabdulhakim/mengaji.git
cd mengaji
flutter pub get
```

### 2. Run Locally (Debug Mode)

Debug builds work out of the box with no secrets required:

```bash
flutter run
```

To target a specific platform:

```bash
flutter run -d android
flutter run -d chrome
```

### 3. Optional Configuration (Release Signing & Google Drive Backup)

- **Custom API Gateway URL:** Override the default caching gateway at build/run time without editing source code:
  ```bash
  flutter run --dart-define=API_BASE_URL=https://api.yourdomain.com
  ```
- **Android Release Signing:** Copy [`android/key.properties.example`](android/key.properties.example) to `android/key.properties` and populate it with your own release keystore credentials. If `android/key.properties` is absent, Gradle safely falls back to the debug signing config for local development and CI builds.
- **Google Sign-In & Drive Backup:** To test Google Drive Backup/Restore with your own Firebase / Google Cloud project, place your own `google-services.json` under `android/app/` (and `GoogleService-Info.plist` under `ios/Runner/`). Both files are git-ignored by default and must never be committed.

---

## Testing & Code Quality

Mengaji enforces strict static typing (`strict-casts`, `strict-inference`, `strict-raw-types`, and `riverpod_lint`) and maintains **231 unit and widget tests** across `core`, `data`, `domain`, and `presentation` layers—including Zip-Slip archive traversal security tests and 7–11 inch tablet responsive layout tests.

```bash
# Run static analysis (must pass with 0 issues)
flutter analyze

# Run the full test suite
flutter test

# Run tests with code coverage
flutter test --coverage
```

---

## Optional Self-Hosted Backend Gateway

The [`backend/`](backend/) directory contains an optional lightweight Node.js gateway (`server.js`) with Docker support, built-in per-IP rate limiting, strict parameter validation, and configurable CORS. It provides:
- OTA zipped Al-Qur'an dataset hosting
- Caching proxy for Qur'an and prayer schedule APIs
- Geohash-based caching for Overpass mosque lookups and OSRM routing

The mobile app includes automatic fallback to public APIs whenever the gateway is unreachable. See [`backend/README.md`](backend/README.md) for environment variables, API endpoints, and Docker Compose deployment instructions.

```bash
cd backend
npm install
npm start
```

---

## Third-Party Data & Asset Attribution

Mengaji relies on open Islamic datasets, maps, and open-licensed typography:

- **Arabic Typography:** *Scheherazade New* by SIL International, licensed under the [SIL Open Font License 1.1](assets/fonts/OFL.txt).
- **Al-Qur'an Text, Translations & Recitations:** [Quran.com API v4](https://api-docs.quran.com/), [Al-Quran Cloud](https://alquran.cloud/), and Islamic Network CDN.
- **Prayer Time Data:** [MyQuran API](https://api.myquran.com/) and offline astronomical calculation via [`adhan`](https://pub.dev/packages/adhan).
- **Maps & Mosque Routing:** Map data © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright) (ODbL), [Overpass API](https://overpass-api.de/), and [Project OSRM](https://project-osrm.org/).

Full third-party notices are available in [`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md).

---

## Contributing

Contributions, bug reports, and feature ideas are very welcome! Please review:
- [`CONTRIBUTING.md`](CONTRIBUTING.md) — Development setup, architecture conventions, and PR checklist.
- [`CODE_OF_CONDUCT.md`](CODE_OF_CONDUCT.md) — Community behavior standards.
- [`SECURITY.md`](SECURITY.md) — Responsible disclosure guidelines for security issues.

---

## Privacy Policy

See [`PRIVACY_POLICY.md`](PRIVACY_POLICY.md) for full details on device permissions, offline-first storage, optional Google Drive backup, and third-party APIs.

---

## License

This project is licensed under the **MIT License** — see the [`LICENSE`](LICENSE) file for details.
Third-party fonts and external data sources remain subject to their respective licenses listed in [Third-Party Data & Asset Attribution](#third-party-data--asset-attribution).
