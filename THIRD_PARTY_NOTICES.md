# Third-Party Notices & Attributions

**Mengaji** builds upon open-source software, open-licensed typography, and public Islamic and geospatial datasets. We gratefully acknowledge the following contributors and providers:

---

## 1. Bundled Typography

### Scheherazade New
- **Files:** `assets/fonts/ScheherazadeNew-Regular.ttf`, `assets/fonts/ScheherazadeNew-Bold.ttf`
- **Copyright:** Copyright (c) 1994–2023 SIL International (https://www.sil.org/)
- **License:** SIL Open Font License (OFL), Version 1.1
- **License Text:** Included in [`assets/fonts/OFL.txt`](assets/fonts/OFL.txt)

---

## 2. External Data & API Providers

- **Al-Qur'an Text, Translations & Tajweed Metadata:** [Quran.com API v4](https://api-docs.quran.com/) and [Al-Quran Cloud](https://alquran.cloud/).
- **Murottal Audio Recitations:** Islamic Network CDN (`cdn.islamic.network`).
- **Prayer Time Data:** [MyQuran API v2](https://api.myquran.com/) and offline astronomical calculations via the [`adhan`](https://pub.dev/packages/adhan) Dart package.
- **Maps, Mosque Discovery & Routing:**
  - Map data © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright), available under the Open Database License (ODbL).
  - Nearby POI queries via [Overpass API](https://overpass-api.de/).
  - Route calculation via [Project OSRM](https://project-osrm.org/).
- **Optional Cloud Backup:** Google Sign-In and Google Drive API (`appDataFolder` scope) governed by Google API Services User Data Policy.

---

## 3. Audio Assets Notice

- Bundled Adhan audio files (`assets/audio/adzan_biasa.mp3`, `assets/audio/adzan_subuh.mp3`, and corresponding Android notification raw resources) are included solely for non-commercial religious prayer alert functionality within the app. If you are a rights holder with attribution updates or removal requests, please open an issue or contact the maintainer via [`SECURITY.md`](SECURITY.md) and the asset will be updated promptly.

---

## 4. Open-Source Packages

Mengaji uses open-source Flutter, Dart, and Node.js packages listed in [`pubspec.yaml`](pubspec.yaml) and [`backend/package.json`](backend/package.json), each distributed under its respective license (MIT, BSD-3-Clause, Apache-2.0, etc.).
