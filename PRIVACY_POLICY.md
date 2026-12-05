# Privacy Policy — Mengaji

**Last updated:** December 5, 2026  
*Languages: [English](#english) | [Bahasa Indonesia](#bahasa-indonesia)*

---

<a id="english"></a>
## English

The **Mengaji** application ("the App") is developed to assist users in their daily Islamic worship activities. Your privacy is important to us. This Privacy Policy explains what information the App accesses, how it is used, and how your data is protected.

### 1. Information We Access

Mengaji is designed as an **offline-first** application and does not require user registration or collect personally identifiable information unless you explicitly enable optional features.

#### a. Location Data
The App requests access to your device location (GPS / network) solely to:
- Calculate accurate prayer times for your geographic coordinates.
- Determine the precise Qibla bearing and distance to the Kaaba on your device.
- Discover nearby mosques/mushollas and compute walking/driving routes via OpenStreetMap services (Overpass API & OSRM).

We do **not** track your movement history, build location profiles, or sell location data to third parties.

#### b. Google Account (Optional Backup & Restore)
If you voluntarily sign in with Google to use **Backup & Restore**:
- Authentication is handled directly by Google Play Services / Google Sign-In; we never see or store your Google password.
- The App requests access strictly to the private Google Drive `appDataFolder` scope to store and restore your own encrypted-in-transit Mengaji backup files (bookmarks, last-read progress, and preferences).

#### c. Local Storage
The App uses local app storage to:
- Store the offline 30-Juz Al-Qur'an SQLite database, Tajweed data, and user preferences.
- Cache or save Murottal/Adhan audio files and local backup archives when requested.

### 2. How Information Is Used

Accessed information is used exclusively to:
- Deliver core worship features (Al-Qur'an, Prayer Times, Adhan alerts, Qibla Compass, and Nearest Mosque Finder).
- Back up and restore your app data to your personal Google Drive when explicitly initiated by you.
- Schedule exact local Adhan notifications on your device.

**WE DO NOT SELL, RENT, OR TRADE USER PERSONAL INFORMATION TO THIRD PARTIES.**

### 3. App Permissions

Depending on the features you use, the App may request:
- **Location:** For prayer time calculations, Qibla compass calibration, and nearby mosque search.
- **Notifications:** To display prayer time reminders and Adhan alerts.
- **Alarms & Reminders (Exact Alarm):** To deliver timely Adhan notifications even in low-power modes.
- **Network Access:** To download the initial offline Qur'an dataset, stream Murottal audio, fetch map tiles/routes, and perform optional Google Drive backups.

### 4. Third-Party Services & APIs

The App communicates with the following services to provide content and optional cloud features:
- **Mengaji Caching Gateway (`mengaji.zhntopup.com`):** A lightweight caching proxy operated by the developer to accelerate OTA Qur'an dataset downloads, prayer schedule lookups, and Geohash-cached mosque queries (with automatic fallback to public APIs).
- **Google Play Services & Google Drive API (`appDataFolder`):** Used only when you opt into Google Drive Backup & Restore.
- **Quran.com API, Al-Quran Cloud & Islamic Network CDN:** For Qur'an text, Tajweed metadata, translations, and Murottal audio streaming.
- **MyQuran API:** For Indonesian city/regency prayer schedule references.
- **OpenStreetMap, Overpass API & Project OSRM:** For map tiles, nearby mosque discovery, and route calculation.

### 5. Security

We use HTTPS across all network requests and apply industry-standard safeguards to protect your data. However, no method of electronic transmission or storage is 100% infallible, and we cannot guarantee absolute security.

### 6. Changes to This Privacy Policy

We may update this Privacy Policy from time to time. Any changes will be posted on this page with an updated effective date.

### 7. Contact Us

If you have questions or requests regarding this Privacy Policy, please contact the developer via the email address listed on the [Google Play Store listing](https://play.google.com/store/apps/details?id=com.zantech.mengaji) or open a discussion on the project repository.

---

<a id="bahasa-indonesia"></a>
## Bahasa Indonesia

Aplikasi **Mengaji** ("Aplikasi") dikembangkan sebagai sarana untuk membantu pengguna dalam aktivitas ibadah sehari-hari. Privasi Anda sangat penting bagi kami. Kebijakan Privasi ini menjelaskan informasi apa saja yang diakses Aplikasi, bagaimana penggunaannya, dan bagaimana kami melindunginya.

### 1. Informasi yang Kami Akses

Aplikasi dirancang dengan prinsip **offline-first** dan tidak mewajibkan pendaftaran akun maupun mengumpulkan data pribadi secara eksplisit, kecuali fitur opsional yang Anda aktifkan secara sukarela.

#### a. Data Lokasi (Location)
Aplikasi membutuhkan akses lokasi perangkat Anda (GPS/Jaringan) semata-mata untuk:
- Menghitung jadwal sholat yang akurat sesuai posisi geografis Anda.
- Menentukan arah Kiblat dan jarak ke Ka'bah secara presisi di perangkat Anda.
- Mencari masjid/musholla terdekat dan menghitung rute navigasi melalui layanan OpenStreetMap (Overpass API & OSRM).

Kami tidak menyimpan riwayat pergerakan lokasi Anda untuk pelacakan maupun memperjualbelikan data lokasi kepada pihak ketiga.

#### b. Akun Google (Cadangan & Pemulihan Opsional)
Jika Anda memilih masuk dengan Akun Google untuk menggunakan fitur **Backup & Restore**:
- Autentikasi ditangani langsung oleh layanan Google; kami tidak pernah melihat atau menyimpan kata sandi Google Anda.
- Aplikasi hanya meminta akses khusus ke folder tersembunyi `appDataFolder` di Google Drive pribadi Anda untuk menyimpan dan memulihkan file cadangan data Aplikasi.

#### c. Penyimpanan Lokal
Aplikasi menggunakan penyimpanan lokal perangkat untuk menyimpan database offline Al-Qur'an 30 Juz, cache audio murottal/adzan, serta file cadangan lokal saat diminta pengguna.

### 2. Penggunaan Informasi

Informasi digunakan semata-mata untuk menyediakan fungsionalitas utama ibadah, penjadwalan notifikasi Adzan, dan pencadangan data ke Google Drive pribadi pengguna.

**KAMI TIDAK MENJUAL, MEMPERDAGANGKAN, ATAU MENYEWA INFORMASI PRIBADI PENGGUNA KEPADA PIHAK KETIGA.**

### 3. Izin Aplikasi (App Permissions)

- **Lokasi (Location):** Untuk jadwal sholat, arah kiblat, dan pencarian masjid terdekat.
- **Notifikasi (Notifications):** Untuk menampilkan pengingat dan suara Adzan.
- **Alarm & Pengingat (Exact Alarm):** Untuk memastikan notifikasi Adzan berbunyi tepat waktu.
- **Akses Jaringan:** Untuk mengunduh dataset Al-Qur'an, streaming murottal, peta masjid, dan autentikasi Google Drive opsional.

### 4. Layanan Pihak Ketiga

- **Server Caching Gateway Mengaji (`mengaji.zhntopup.com`):** Server proxy caching ringan milik pengembang untuk mempercepat unduhan dataset Al-Qur'an, jadwal sholat, dan pencarian masjid berbasis Geohash (dengan fallback otomatis ke API publik).
- **Google Play Services & Google Drive API (`appDataFolder`):** Hanya digunakan jika Anda mengaktifkan fitur Backup/Restore.
- **Quran.com API, Al-Quran Cloud & Islamic Network CDN:** Untuk teks Al-Qur'an, tajwid, terjemahan, dan audio murottal.
- **MyQuran API:** Untuk referensi jadwal sholat kabupaten/kota di Indonesia.
- **OpenStreetMap, Overpass API & Project OSRM:** Untuk peta, pencarian masjid terdekat, dan rute navigasi.

### 5. Keamanan & Pembaruan

Seluruh komunikasi jaringan menggunakan HTTPS. Kebijakan Privasi ini dapat diperbarui sewaktu-waktu dan setiap perubahan akan dipublikasikan pada halaman ini.

### 6. Kontak Kami

Jika Anda memiliki pertanyaan mengenai Kebijakan Privasi ini, hubungi kami melalui email pengembang yang tertera pada halaman [Google Play Store Mengaji](https://play.google.com/store/apps/details?id=com.zantech.mengaji).
