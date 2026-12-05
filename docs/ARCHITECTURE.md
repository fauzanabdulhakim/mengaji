# Architecture Guide

**Mengaji** is engineered around **Clean Architecture** combined with **MVVM (Model–View–ViewModel)** and **Riverpod**, prioritizing **offline-first reliability**, **testability**, and **responsive multi-device layouts**.

---

## 1. Layered Dependency Flow

Dependencies strictly point inward toward the pure Dart **Domain** layer:

```mermaid
flowchart TD
    UI["Presentation Layer<br/>(Views, Widgets, Riverpod ViewModels)"]
    Domain["Domain Layer<br/>(Entities, Repository Contracts, Use Cases)"]
    Data["Data Layer<br/>(Repositories Impl, SQLite DAOs, Remote Clients, Services)"]
    Core["Core Infrastructure<br/>(Theme, Router, Audio, Notifications, Responsive, Location)"]

    UI --> Domain
    UI --> Core
    Data --> Domain
    Data --> Core
```

### Layer Responsibilities

| Layer | Directory | Responsibility | Rules |
| --- | --- | --- | --- |
| **Domain** | `lib/domain/` | Entities (`Surah`, `Ayah`, `PrayerTimes`, `Mosque`), abstract repository interfaces, and focused use cases. | Pure Dart only. Must **never** import Flutter UI widgets, `sqflite`, or `dio`. |
| **Data** | `lib/data/` | Concrete repository implementations, SQLite database & DAOs, remote API clients, OTA dataset installer, and Google Drive backup services. | Implements domain contracts; handles caching, fallbacks, and archive safety. |
| **Presentation** | `lib/presentation/` | Feature screens (`views/`), Riverpod state notifiers (`viewmodels/`), and reusable components (`widgets/`). | Communicates with domain/data via Riverpod providers and use cases; zero direct SQL/HTTP calls in widgets. |
| **Core** | `lib/core/` | Shared services: Material 3 theming, `go_router` deep links, 30-day Adhan scheduler, audio playback, location services, and tablet layout tokens. | Reusable cross-cutting infrastructure. |

---

## 2. Offline-First Al-Qur'an Data Flow

Mengaji downloads a compact (~1 MB) zipped dataset containing all 114 Surahs, 6,236 Ayahs, Indonesian translations, and Tajweed rules, verifies archive paths against Zip-Slip attacks, and imports everything into local SQLite.

```mermaid
flowchart LR
    Gate["DatasetGatePage"] --> Downloader["DatasetDownloader<br/>(HTTPS Gateway + Public Fallback)"]
    Downloader --> Installer["DatasetInstaller<br/>(SHA-256 & Zip-Slip Validation)"]
    Installer --> Importer["DataImporter"]
    Importer --> SQLite[("Local SQLite<br/>AppDatabase + QuranDao")]
    SQLite --> Repo["QuranRepositoryImpl"]
    Repo --> VM["QuranViewModel (Riverpod)"]
    VM --> UI["QuranPage / SurahDetailPage"]
```

---

## 3. 30-Day Pre-Scheduled Adhan Pipeline

To ensure prayer reminders fire reliably even when the user is offline for weeks:

1. **Location Resolution:** Resolves coordinates via GPS (`DeviceLocationService`) or stored Indonesian city/regency preference.
2. **Schedule Computation:** Fetches regional schedules (with automatic offline astronomical fallback via `adhan`).
3. **30-Day Scheduling:** `AdhanSchedulerService` pre-schedules exact local notifications (`flutter_local_notifications` + `timezone`) across a rolling 30-day window.
4. **Audio Playback & Stop Handling:** `AdhanAudioService` and `GlobalAdhanHandler` play Subuh or regular Adhan audio and allow one-tap stopping from notifications or inside the app.

---

## 4. Nearest Mosque Discovery & Routing

1. Queries the Geohash-cached gateway (`/api/v1/mosques`) with automatic fallback to public Overpass API.
2. Computes driving/walking routes via OSRM (`/api/v1/mosques/route` or public OSRM fallback).
3. Tracks live user progress along the route with arrival detection and post-arrival summary feedback.

---

## 5. Responsive Design System (Phones & 7–11" Tablets)

Mengaji uses `WindowSizeClass` (`lib/core/responsive/window_size_class.dart`), `LayoutTokens`, and `ResponsiveContainer` to adapt padding, typography scale, grid column counts, and navigation ergonomics smoothly across compact smartphones and 7–11 inch tablets.

---

## 6. Testing Strategy

Automated verification spans all four architectural layers (`231` tests across `38` test files):

- **Core tests:** Location normalization, responsive layout tokens, and router/service utilities.
- **Domain tests:** Entity equality and use-case behavior (`GetSurahsUseCase`, `GetPrayerTimesUseCase`, `SearchNearbyMosquesUseCase`, `ToggleBookmarkUseCase`).
- **Data tests:** SQLite caching via `sqflite_common_ffi`, Zip-Slip archive security (`zip_slip_security_test.dart`), and repository fallback logic.
- **Presentation tests:** ViewModels, tablet responsive layouts (`tablet_responsive_layout_test.dart`), and widget rendering.

For deeper context on the Use Cases layer and TDD conventions, see [`docs/adr/0001-use-cases-layer-and-testing-strategy.md`](adr/0001-use-cases-layer-and-testing-strategy.md).
