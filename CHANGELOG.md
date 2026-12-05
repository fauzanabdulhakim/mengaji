# Changelog

All notable changes to **Mengaji** will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added
- Open-source community documentation (`LICENSE`, `CONTRIBUTING.md`, `CODE_OF_CONDUCT.md`, `SECURITY.md`, `CHANGELOG.md`).
- GitHub Actions CI workflow (`.github/workflows/ci.yml`), Dependabot configuration, and structured Issue/PR templates.
- `android/key.properties.example` template and SIL Open Font License (`assets/fonts/OFL.txt`) for Scheherazade New.

### Changed
- Made Android `release` signing configuration conditional on `android/key.properties` so contributors and CI environments can build debug/test artifacts without production signing keys.
- Strengthened `.gitignore` patterns to guard against accidental secret, certificate, and environment file commits.
- Updated `README.md`, `PRIVACY_POLICY.md`, and `pubspec.yaml` metadata to professional English standards.

---

## [1.0.5] - 2026-12-01

### Added
- **Material 3 UI Migration & Adaptive Tablet Support:** Migrated core components to `material_ui` and introduced `WindowSizeClass` + `ResponsiveContainer` optimizations for 7–11 inch tablets.
- **30-Day Pre-Scheduled Adhan Alerts:** Pre-schedules exact Adhan notifications up to 30 days ahead with reliable stop controls directly from the notification and global Adhan handler.
- **Clean Architecture Use Cases & Automated Test Suite:** Introduced dedicated domain use cases (`GetSurahsUseCase`, `GetPrayerTimesUseCase`, `SearchNearbyMosquesUseCase`, `ToggleBookmarkUseCase`), true offline-first SQLite caching, Zip-Slip archive extraction protection, and **231 unit and widget tests**.
- **Enhanced Ayah Share Cards:** Redesigned shareable Ayah image cards with crisp Uthmani typography and deep-link support.

### Changed
- Upgraded Android Gradle build tooling to Gradle 9.5 and refined release R8/ProGuard optimization.
- Improved Al-Qur'an Surah detail rendering performance and scroll responsiveness.
- Made the Islamic Fasting Calendar scrollable with consistent date cell sizing across screen densities.

---

## [1.0.4] - 2026-02-13

### Added
- **Nearest Mosque Turn-by-Turn Navigation:** Added live arrival detection, typing/loading indicators, and a post-arrival trip summary popup powered by OpenStreetMap and OSRM.

### Changed
- Externalized Android release keystore configuration out of build scripts, enforced HTTPS defaults across endpoints, and enabled R8 minification & resource shrinking.
- Resized adaptive Android launcher icons for modern Android icon masks.

### Fixed
- Fixed Google Sign-In flow, backup timestamp timezone handling, and removed intrusive auto-restore during onboarding.

---

## [1.0.3] - 2026-02-08

### Added
- **Google Drive Cloud Backup & Restore:** Back up and restore bookmarks, last-read state, and preferences via a streamlined bottom sheet using Google Drive `appDataFolder`.
- **Enhanced Murottal Audio Experience:** Added top notification banners for audio status, Qari validation, and improved mini player controls.

### Fixed
- Fixed notification scheduling reliability and asset bundling in release builds.
- Resolved `ShowcaseController` crash by checking widget mount state prior to triggering walkthrough steps.

---

## [1.0.2] - 2026-01-08

### Added
- **Nearest Mosque Map Optimization:** Added Geohash caching and smoother map marker clustering for nearby mosque discovery.
- **Adhan Audio & Bookmark Navigation:** Added dedicated Subuh/regular Adhan playback and instant jump-to-Ayah navigation from bookmarks.

---

## [1.0.0] - 2025-11-28

### Added
- Initial release of **Mengaji** featuring Digital Al-Qur'an (114 Surahs), Tajweed display, Murottal audio playback, Prayer Times schedule, Qibla compass, Digital Tasbih, and Light/Dark themes.
