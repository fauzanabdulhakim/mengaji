# 0001. Introduksi Layer UseCases dan Strategi Pengujian Mandiri

Status: accepted  
Tanggal: 2026-11-22  

## Konteks
Aplikasi Mengaji sebelumnya membiarkan layer ViewModel (Riverpod Notifier/StateNotifier) mengakses `Repository` secara langsung tanpa perantara layer UseCase di `lib/domain/usecases/`. Akibatnya, logika bisnis tercampur dengan logika presentasi/state UI, dan pengujian unit memerlukan mocking terhadap seluruh interface repository yang besar. Selain itu, pengujian widget sebelumnya hanya menguji mockup dummy lokal dan bukan komponen asli aplikasi.

## Keputusan
1. **Layer UseCases Diterapkan:** Seluruh interaksi aturan bisnis utama (seperti pengambilan daftar surah, perhitungan jadwal sholat, pencarian masjid terdekat, dan penandaan bookmark) dikapsulkan ke dalam kelas UseCase tunggal di `lib/domain/usecases/`.
2. **Injeksi Dependency via Riverpod:** Setiap UseCase didaftarkan sebagai `Provider<T>` standar Riverpod dan diinjeksikan ke ViewModel terkait.
3. **Standar Pengujian Bertingkat:**
   - Layer Domain & Data diuji 100% menggunakan Unit Test murni dengan mock dependencies.
   - Layer Presentasi diuji menggunakan Widget Test asli aplikasi dengan memanfaatkan `ProviderScope(overrides: [...])` untuk menyuntikkan mock UseCase/Repository.
4. **Pembaruan Bertahap (Staged Upgrade):** Pembaruan dependensi dipisahkan antara safe-upgrade (patch/minor) di tahap awal dan migrasi dependensi major di tahap tersendiri.

## Konsekuensi
- Membutuhkan penambahan berkas UseCase baru dan sedikit boilerplate injeksi Riverpod.
- Keuntungan: Pemisahan tanggung jawab murni (*Single Responsibility Principle*), kode jauh lebih mudah dipelihara, dan unit test dapat dijalankan secara terisolasi tanpa efek samping jaringan atau platform.
