# Audit Mendalam Responsivitas & Kualitas Visual UI/UX Tablet (7"–11") — Aplikasi Mengaji

- **Tanggal Audit:** 1 Desember 2026
- **Repositori:** `mengaji` (`v1.0.5+5`)
- **Target Perangkat:** Tablet Android/iPad ukuran **7 inci sampai 11 inci** (termasuk **Pixel Tablet 11"**), orientasi **Portrait** maupun **Landscape**, serta mode *multi-window / split-screen*.
- **Sifat Audit:** *Read-only* terhadap kode sumber & konfigurasi proyek (tidak ada file aplikasi yang dimodifikasi). Seluruh klaim diverifikasi terhadap kode sumber lokal (`lib/`, `android/`, `ios/`, `test/`) dan standar resmi primer (Material Design 3, Flutter Adaptive & Responsive Design, serta Android Adaptive / Large Screen App Quality Guidelines).

---

## 1. Ringkasan Eksekutif & Skor Kesiapan Tablet 7"–11"

### 1.1. Jawaban Tegas: Apakah Aplikasi Sudah Responsif & Menarik di Tablet 7"–11"?

**Belum sepenuhnya responsif dan belum menarik secara visual untuk kelas tablet 7"–11".**

Saat ini aplikasi **Mengaji** baru berada pada level **Android Large Screen Tier 3 (Baseline / Ready dengan sejumlah catatan kritis)** dan **belum mencapai Tier 2 (Adaptive Optimized)**. Pengembang sebelumnya memang sudah melakukan langkah awal yang positif — tidak mengunci orientasi di Android/iOS, menambahkan `NavigationRail` pada `>= 720dp`, serta membungkus sebagian besar daftar utama dengan `Center > ConstrainedBox(maxWidth: 480–860)`.

Namun, pendekatan yang dipakai masih bersifat **"tampilan ponsel ditaruh di kotak tengah" (*Phone-UI-in-a-Box*)**, bukan desain adaptif sejati untuk layar lebar, dan masih menyisakan **risiko *RenderFlex overflow*, tumpang-tindih visual, hilangnya *state* saat rotasi, serta halaman/modal yang melar penuh (*stretched UI*) hingga ~1248 dp** di Pixel Tablet 11" Landscape.

### 1.2. Kartu Skor Kesiapan Tablet (7"–11")

| Dimensi Penilaian | Skor | Status | Ringkasan Kondisi Saat Ini |
| --- | :---: | --- | --- |
| **1. Konfigurasi Platform, Orientasi & Resizability** | **90 / 100** | Baik | Tidak ada penguncian orientasi (`AndroidManifest.xml`, `Info.plist`, maupun `SystemChrome`). Mendukung rotasi dan *multi-window*. |
| **2. Navigasi Global Adaptif (`ScaffoldWithNav`)** | **55 / 100** | Perlu Perbaikan | Breakpoint `>= 720dp` melewatkan Tablet 7" Portrait (`600dp`), meremount `PageView` saat melewati `720dp` (hilang *state*), belum mendukung *Extended Rail* di 11" Landscape (`1280dp`), dan tidak punya `SafeArea` pada `NavigationRail`. |
| **3. Pemanfaatan Ruang & Canonical Layout** | **40 / 100** | Kurang | Hampir semua layar tetap 1 kolom vertikal dengan 400–520 dp ruang kosong di 11" Landscape. Belum ada *List-Detail* (Al-Qur'an, Peta Masjid) maupun *2-Pane / Bento Grid* (Home, Sholat, Kalender, Kiblat, Tasbih, Pengaturan). |
| **4. Ketahanan Landscape Tinggi Terbatas (600–800 dp)** | **48 / 100** | Kritis | Risiko *overflow* pasti di `NearestMosquePage` summary popup, risiko *overflow*/terjepit keyboard di `PrayerPage` bottom sheet lokasi, kompas `QiblaPage` berisiko menabrak header/overflow, `TasbihPage` terpaksa *scroll*, dan header statis `SurahDetailPage` memakan ~43% tinggi layar di 7" Landscape. |
| **5. Pencegahan Stretched UI & Komponen Modal** | **50 / 100** | Kurang | 3 layar penuh (`OnboardingPage`, `SmartSearchPage`, `BackupRestorePage`), 2 overlay banner (`GlobalAdhanHandler`, `_TopNotification`), 2 `Dialog` (`Qari`, `Tajwid`), dan 4 `BottomSheet` tidak dibatasi lebarnya sehingga melar hingga ~1200–1248 dp. |
| **6. Konsistensi Sistem Desain & Pengujian Tablet** | **45 / 100** | Kurang | 10 nilai `maxWidth` berbeda (*hardcoded* `400`–`860`), *shimmer* melompat lebar saat data masuk, `AppTheme` tanpa konfigurasi `NavigationRail`/`BottomSheet`/`Dialog`, dan belum ada *widget test* tablet terhadap widget produksi. |
| **Skor Total Kesiapan Tablet 7"–11"** | **55 / 100** | **Tier 3 (Belum Optimal)** | **Layak jalan dasar di Portrait, namun bermasalah di 7" Landscape & terasa kosong/melar di 11" Landscape.** |

---

## 2. Referensi Standar Primer & Pemetaan ke Tablet 7"–11"

Audit ini mengukur kode sumber terhadap tiga standar primer resmi industri:

### 2.1. Material Design 3 — Window Size Classes, Margin & Canonical Layouts

Berdasarkan spesifikasi resmi **Material Design 3 (`m3.material.io`)**:
1. **Window Size Classes (Breakpoints Lebar):**
   - **Compact (`< 600 dp`)**: Ponsel portrait; navigasi bawah (`NavigationBar`), tata letak 1 panel.
   - **Medium (`600 – 839 dp`)**: Tablet 7" portrait, foldable terbuka, tablet 10"–11" portrait; navigasi berpindah ke **`NavigationRail`**, margin tepi lebih lega (24 dp).
   - **Expanded (`840 – 1199 dp`)**: Tablet 7" landscape, tablet 10" landscape; **`NavigationRail`** (atau *Expanded Rail* / *Modal Drawer*) + **tata letak 2 panel (*multi-pane*)** dengan *pane spacer* 24 dp dan margin jendela 24 dp.
   - **Large (`1200 – 1599 dp`)**: Tablet 11" landscape seperti **Pixel Tablet (`1280 × 800 dp`)** dan desktop kecil; **Expanded `NavigationRail`** (atau *Permanent Navigation Drawer*) + *multi-pane* penuh.
2. **Height Size Classes (Kritis untuk Landscape Tablet):**
   - **Compact Height (`< 480 dp`)** & **Medium Height (`480 – 899 dp`)**: Tablet 7" Landscape (`600 dp`) dan Pixel Tablet 11" Landscape (`800 dp`) keduanya berada di kelas tinggi **Medium**, sehingga ruang vertikal ketat — komponen header non-scrollable besar, `Dialog`/`BottomSheet` tinggi tetap, atau tombol melingkar berjarak vertikal besar sangat rentan terpotong atau *overflow*.
3. **Canonical Layouts M3:**
   - **List-Detail**: Daftar item di panel kiri + detail konten di panel kanan pada `>= 840 dp` (ideal untuk `QuranPage` + `SurahDetailPage` dan `NearestMosquePage`).
   - **Supporting Pane**: Konten utama di satu panel + panel informasi/kontrol pendukung di panel samping (ideal untuk `PrayerPage`, `CalendarPage`, `QiblaPage`, `TasbihPage`).
   - **Feed**: Kisi kartu multi-kolom adaptif (ideal untuk `HomeScreen` dan hasil `SmartSearchPage`).
4. **Komponen Modal & Keterbacaan Tipografi M3:**
   - **Bottom Sheet**: Lebar maksimal **`640 dp`** pada layar `> 640 dp`, dipusatkan dengan margin samping minimal `56 dp`.
   - **Panjang Baris Bacaan (*Reading Measure*)**: Optimal **40–60 karakter/baris** (batas atas nyaman ~75–80 karakter; M3 mengingatkan layar lebar mudah mendorong baris hingga 120 karakter jika tidak dibatasi lebar/margin atau dipecah kolom).

### 2.2. Flutter Adaptive & Responsive Design (`docs.flutter.dev/ui/adaptive-responsive`)

Prinsip resmi Flutter yang menjadi tolok ukur audit kode:
1. **Desain berdasarkan ruang tersedia (*available constraints*), bukan tipe perangkat (*hardware check*) atau orientasi saja** — tablet bisa masuk *split-screen* dengan lebar seperti ponsel.
2. **Pemilihan API yang tepat:**
   - Gunakan `MediaQuery.sizeOf(context)` / `MediaQuery.paddingOf(context)` (bukan `MediaQuery.of(context)`) untuk level makro agar tidak memicu *rebuild* berlebih saat *keyboard* atau properti lain berubah.
   - Gunakan `LayoutBuilder` untuk keputusan adaptif level komponen/sub-panel.
3. **Cegah *stretched full-width lists & forms***: Ubah daftar vertikal datar menjadi grid adaptif (`SliverGridDelegateWithMaxCrossAxisExtent`) atau pecah menjadi *Master-Detail* / 2 kolom; batasi blok bacaan dan formulir dengan `ConstrainedBox`.
4. **Jaga stabilitas pohon widget saat melewati breakpoint** agar rotasi/resize tidak mereset *state* atau *scroll position*.

### 2.3. Android Adaptive / Large Screen App Quality Guidelines (`developer.android.com`)

1. **Tier 3 (Adaptive Ready — Baseline):** Tidak di-*letterbox*, mendukung semua orientasi & *resizability* (terlebih mulai Android 16/API 36+, sistem mengabaikan kunci orientasi dan `resizeableActivity="false"` pada layar `sw >= 600dp`), serta bebas *crash*/konten terpotong saat rotasi atau *multi-window*.
2. **Tier 2 (Adaptive Optimized — Target Direkomendasikan):** Tata letak adaptif sejati lintas breakpoint (7" portrait sampai 11" landscape), *multi-pane* alih-alih UI ponsel melar, dukungan input eksternal (keyboard, mouse, stylus) yang rapi.
3. **Tier 1 (Adaptive Differentiated):** Dukungan postur *foldable*, *multi-instance*, *drag-and-drop*, dan *hover/scrollbar/shortcuts* kelas desktop.

### 2.4. Pemetaan 4 Profil Viewport Target Audit

| Profil Perangkat Target | Dimensi Logis (dp) | Rasio | M3 Width Class | M3 Height Class | Area Konten Setelah Rail (jika Rail aktif) | Risiko Utama yang Diuji |
| --- | --- | :---: | --- | --- | --- | --- |
| **A. Tablet 7" Portrait** | `~600 × 960 dp` | 5:8 | **Medium** (`600–839`) | Expanded (`>= 900`) | `~520 × 960 dp` (Rail 80dp) | Breakpoint `720dp` saat ini **salah jatuh ke mode ponsel** (`NavigationBar` tanpa label). |
| **B. Tablet 7" Landscape** | `~960 × 600 dp` | 8:5 | **Expanded** (`840–1199`) | **Medium (Ketat!)** | `~880 × 600 dp` (Rail 80dp) | **Zona paling rawan *overflow***: tinggi efektif di dalam `ToolsPage`/`SchedulePage` tinggal `~480–500 dp` (atau `< 250 dp` saat keyboard muncul). |
| **C. Tablet 10"–11" Portrait** (mis. Pixel Tablet Portrait) | `~800 × 1280 dp` | 5:8 | **Medium** (`800dp`, mendekati Expanded) | Expanded | `~720 × 1280 dp` (Rail 80dp) | Tampilan 1 kolom vertikal terasa memanjang; sheet bawah & overlay melebar jika tanpa batas. |
| **D. Tablet 10"–11" Landscape** (Pixel Tablet 11", `2560×1600 @ 2.0x`) | `~1280 × 800 dp` | 16:10 | **Large** (`1200–1599`) | Medium (`800dp`) | `~1200 × 800 dp` (Rail 80dp) atau `~1040 × 800 dp` (Extended Rail 240dp) | **Zona paling rawan *stretched UI* & ruang kosong masif** (400–520 dp kosong di kiri-kanan); peluang terbesar untuk *List-Detail* & 2 kolom. |

---

## 3. Audit Konfigurasi Platform & Pola Global

### 3.1. Konfigurasi Android, iOS & Entry Point

| Komponen | Lokasi Kode | Temuan | Status |
| --- | --- | --- | :---: |
| **Android Manifest** | `android/app/src/main/AndroidManifest.xml:20-28` | `MainActivity` tidak memasang `android:screenOrientation` dan tidak memasang `android:resizeableActivity="false"`. `android:configChanges` lengkap (`orientation\|screenSize\|smallestScreenSize\|screenLayout\|density\|...`) dan `windowSoftInputMode="adjustResize"`. | Baik |
| **Android SDK Target** | `android/app/build.gradle.kts:24, 38` | `compileSdk = 37`, `targetSdk = flutter.targetSdkVersion`. Di Android 16+ (API 36+), kepatuhan adaptif `sw >= 600dp` menjadi wajib karena OS memaksa *resizability* penuh. | Baik (Perlu Kesiapan UI) |
| **iOS / iPadOS Orientations** | `ios/Runner/Info.plist:31-43` | `UISupportedInterfaceOrientations~ipad` mendukung 4 orientasi penuh (`Portrait`, `PortraitUpsideDown`, `LandscapeLeft`, `LandscapeRight`). | Baik |
| **SystemChrome Lock** | Pencarian seluruh `lib/**/*.dart` | **0 pemanggilan** `SystemChrome.setPreferredOrientations`. Tidak ada kunci orientasi di sisi Dart. | Baik |
| **App Entry & Theme** | `lib/main.dart:26-53`, `lib/core/theme/app_theme.dart:20-38` | `AppTheme` hanya mengonfigurasi `appBarTheme` dan `navigationBarTheme`. **Belum ada** `navigationRailTheme`, `bottomSheetTheme` (mis. `constraints: BoxConstraints(maxWidth: 640)`), maupun `dialogTheme`. | Kurang |

### 3.2. Audit Navigasi Global (`ScaffoldWithNav`)

Lokasi: `lib/presentation/widgets/scaffold_with_nav.dart:194-315`

1. **Breakpoint Tidak Sesuai M3 (`>= 720dp` vs M3 `>= 600dp`)** — `scaffold_with_nav.dart:197`:
   - Komentar berbunyi *"Pada layar tablet atau layar lebar (>= 720dp), gunakan NavigationRail"*.
   - Akibatnya, pada **Tablet 7" Portrait (`600 × 960 dp`)**, aplikasi tetap menampilkan `NavigationBar` bawah dengan `labelBehavior: NavigationDestinationLabelBehavior.alwaysHide` (`scaffold_with_nav.dart:273`). Lima ikon telanjang tersebar melintang sepanjang 600 dp tanpa label teks — tidak ergonomis dan melanggar pedoman M3 Medium.
2. **Remount `PageView` & Kehilangan State Saat Rotasi Melewati `720dp`** — `scaffold_with_nav.dart:199-313`:
   - Cabang `if (isTablet)` mengembalikan `Scaffold(body: Row(children: [NavigationRail, VerticalDivider, Expanded(child: PageView(...))]))`, sedangkan cabang `else` mengembalikan `Scaffold(body: PageView(...), bottomNavigationBar: NavigationBar(...))`.
   - Karena struktur pohon widget berbeda dan `PageView` tidak diberi `GlobalObjectKey` atau dipertahankan dalam satu `Scaffold` tunggal, **setiap kali lebar layar melintasi `720dp`** (terjadi pasti saat memutar Tablet 7" dari Portrait `600dp` ke Landscape `960dp`, atau saat mengubah lebar *split-screen* di Pixel Tablet 11"), Flutter menghancurkan dan membangun ulang `PageView` beserta seluruh 5 halaman anaknya! State pencarian surah, tab aktif di `ToolsPage`/`SchedulePage`, posisi scroll, dan tampilan peta reset seketika.
3. **Konflik Gestur `PageView` Horizontal di Mode Tablet** — `scaffold_with_nav.dart:246-254`:
   - Penggunaan `PageView` dengan geser horizontal default pada mode `NavigationRail` bertabrakan dengan:
     - `TabBarView` di `ToolsPage` (`tools_page.dart:31`) dan `SchedulePage` (`schedule_page.dart:33`).
     - Gestur *pan/drag* pada peta `FlutterMap` di `NearestMosquePage` (`nearest_mosque_page.dart:553`).
   - Pada mode tablet (`NavigationRail`), standar M3 & Flutter tidak menggunakan *horizontal swipe* antar destinasi top-level; gunakan `IndexedStack` atau `PageView(physics: NeverScrollableScrollPhysics())` + `AnimatedSwitcher`/`FadeThrough`.
4. **Tidak Ada `Extended NavigationRail` pada M3 Large (`>= 1200dp`) & Tidak Ada `SafeArea`** — `scaffold_with_nav.dart:203-243`:
   - Di Pixel Tablet 11" Landscape (`1280 × 800 dp`), rail tetap sempit (`~80dp`) tanpa `extended: true`, tanpa *leading* logo/identitas aplikasi, dan tanpa `SafeArea(right: false)` sehingga di tablet dengan *display cutout* atau *rounded corner* sisi kiri pada landscape, item teratas/terbawah rail berisiko terlalu mepet tepi layar.
   - Selain itu, ukuran ikon destinasi ke-3 (`Ibadah`) tidak konsisten: `size: 32` di `NavigationBar` (`scaffold_with_nav.dart:297-298`), tetapi ukuran standar `24` di `NavigationRail` (`scaffold_with_nav.dart:228-230`).

### 3.3. Audit Pola Responsif Global di Seluruh `lib/`

Hasil pemindaian menyeluruh atas 70+ file Dart di `lib/`:
- **`LayoutBuilder`**: Hanya dipakai di **3 file** (`scaffold_with_nav.dart:194`, `nearest_mosque_page.dart:548`, `onboarding_page.dart:349, 424, 706`). Tidak satu pun layar konten memakai `LayoutBuilder` untuk beralih dari 1 kolom ke 2 kolom atau *List-Detail*!
- **`GridView` / `SliverGrid`**: **0 penggunaan** di seluruh proyek. Seluruh koleksi ditampilkan sebagai `ListView` tunggal atau `Column` statis.
- **`MediaQuery.of(context)` (anti-pattern rebuild berlebih)**: Masih dipakai di 3 tempat (`backup_bottom_sheet.dart:95`, `nearest_mosque_page.dart:758`, `global_adhan_handler.dart:90`) alih-alih `MediaQuery.sizeOf(context)` / `MediaQuery.paddingOf(context)`.
- **Fragmentasi `maxWidth` *hardcoded* (10 nilai berbeda tanpa standar terpusat):**
  - `400` (`nearest_mosque_page.dart:754`), `420` (`nearest_mosque_page.dart:1344`), `440` (`nearest_mosque_page.dart:1422`), `480` (`tasbih_page.dart:167, 233`), `500` (`nearest_mosque_page.dart:655`), `600` (`schedule_page.dart:20`, `tools_page.dart:20`, `nearest_mosque_page.dart:996`), `760` (`prayer_page.dart:185, 301`), `800` (`home_screen.dart:195, 222`, `calendar_page.dart:149, 227`, `settings_page.dart:563, 724`), `840` (`quran_page.dart:149, 209`), `860` (`surah_detail_page.dart:399, 442, 470, 533`).
- **Duplikasi Cabang `kEnableTourGuide`**: `lib/core/constants/feature_flags.dart:6` menyetel `kEnableTourGuide = false`, namun 6 layar utama (`HomeScreen`, `QuranPage`, `SurahDetailPage`, `PrayerPage`, `CalendarPage`, `SettingsPage`) menyalin dua kali seluruh widget tree build-nya. Setiap pembenahan responsivitas berisiko tidak sinkron antara dua cabang tersebut bila tidak direfaktor terlebih dulu.
- **Kesenjangan Widget Test Tablet**: `test/presentation/widgets/navigation_bar_test.dart:140-233` memang memuat grup `Adaptive Navigation Responsive Tests`, tetapi **tidak menguji widget `ScaffoldWithNav` yang asli** — test hanya membangun ulang `LayoutBuilder` tiruan secara inline di dalam test! Tidak ada satupun test yang memverifikasi bebas *overflow* di viewport `600×960`, `960×600`, `800×1280`, dan `1280×800`.

---

## 4. Matriks Audit Detail Per Layar & Widget UI

Legenda Status: **Baik** (siap & proporsional) · **Cukup** (jalan tanpa rusak, tapi ruang terbuang / kurang menarik) · **Bermasalah** (*stretched UI* / distorsi / UX buruk) · **Kritis** (risiko *overflow*, terpotong, atau *broken UX*).

| Layar / Widget | File & Baris Kunci | 7" Portrait (`600×960`) | 7" Landscape (`960×600`) | 10"–11" Portrait (`800×1280`) | 10"–11" Landscape (`1280×800`) | Catatan Audit Eksak |
| --- | --- | :---: | :---: | :---: | :---: | --- |
| **ScaffoldWithNav** | `lib/presentation/widgets/scaffold_with_nav.dart:194-315` | **Bermasalah** | **Kritis** | **Cukup** | **Bermasalah** | `< 720dp` memaksa 7" Portrait memakai `NavigationBar` tanpa label; rotasi 7" Portrait↔Landscape melintasi `720dp` dan meremount `PageView` (state hilang); 11" Landscape belum pakai *Extended Rail* & tidak ada `SafeArea`. |
| **GlobalAdhanHandler** | `lib/presentation/widgets/global_adhan_handler.dart:88-147` | **Bermasalah** | **Bermasalah** | **Bermasalah** | **Bermasalah** | Banner `Positioned(left: 16, right: 16)` melar hingga `1248dp` & menutupi `NavigationRail`; padding atas ganda (`MediaQuery.of(context).padding.top + 8` di baris 90 + `SafeArea(bottom: false)` di baris 97). |
| **HomeScreen** | `lib/presentation/views/home/home_screen.dart:190-280, 326-505` | **Cukup** | **Cukup** | **Cukup** | **Bermasalah** | `ConstrainedBox(maxWidth: 800)` tunggal; di 11" Landscape tersisa `400dp` kosong kiri-kanan (hanya 1 kolom); teks Arab rekomendasi (`titleMedium`, baris 468) terasa kecil di layar besar; kartu "Jumat Berkah" dan 3 kartu utama seharusnya menjadi grid 2 kolom. |
| **QuranPage** | `lib/presentation/views/quran/quran_page.dart:145-288, 319-444` | **Cukup** | **Cukup** | **Cukup** | **Bermasalah** | Hanya daftar 1 kolom (`maxWidth: 840`); belum ada **List-Detail 2 panel** sehingga tap surah melakukan `Navigator.push` full-screen menimpa `NavigationRail`; `_QuranListShimmer` (baris 319–444) tidak memakai `ConstrainedBox` sehingga terjadi *layout jump* dari `1200dp` ke `840dp`. |
| **SurahDetailPage** | `lib/presentation/views/quran/surah_detail_page.dart:394-543, 665-846, 1280-1350, 2219-2671` | **Cukup** | **Kritis** | **Cukup** | **Bermasalah** | (1) Header non-scrollable (`AppBar` + toggle + Bismillah + SearchBar ≈ `260dp`) menyisakan ruang baca minim di 7" Landscape (habis bila keyboard terbuka); (2) `_showQariSelectionDialog` (`CrossAxisAlignment.stretch`, baris 685) & `_showTajweedInfoDialog` (baris 1283) melar ~1200dp; (3) `_SurahDetailShimmer` (baris 2370) & `_TopNotification` (baris 2580) tanpa `maxWidth`; (4) `maxWidth: 860` terlalu lebar untuk terjemahan (~120 kar/baris); (5) `_scrollToAyah` memakai estimasi statis `index * 160.0` (baris 163) yang meleset jauh pada lebar tablet; (6) `_AyahSharePreviewPage` (baris 2219) 1 kolom tunggal. |
| **SmartSearchPage** | `lib/presentation/views/smart_search/smart_search_page.dart:44-289` | **Cukup** | **Bermasalah** | **Bermasalah** | **Bermasalah** | **0 `ConstrainedBox` dan 0 `SafeArea` bawah.** Di 11" Landscape, search bar, chip topik, dan kartu hasil ayat melar penuh `1248dp` (~140 kar/baris). |
| **ToolsPage** | `lib/presentation/views/tools/tools_page.dart:12-44` | **Cukup** | **Bermasalah** | **Cukup** | **Cukup** | `TabBar` memakai ikon + teks bertumpuk vertikal (`~72dp` tinggi) di atas `TabBarView`. Di 7" Landscape, `72dp` ini memperparah penyempitan ruang vertikal bagi `QiblaPage`, `TasbihPage`, dan `NearestMosquePage`. |
| **NearestMosquePage** | `lib/presentation/views/mosque/nearest_mosque_page.dart:548-1520` | **Cukup** | **Kritis** | **Bermasalah** | **Kritis** | (1) `_showSummaryPopup` (`top: 100, bottom: 100`, baris 1402–1513) berisi kolom `~440dp` tanpa `SingleChildScrollView` → **PASTI *RenderFlex overflow* di 7" Landscape (`sisa ~300dp`)**; (2) Map controls `bottom: 130` statis (baris 848) tertutup sheet minimum di 11" Portrait (`12% × 1200 = 144dp`); (3) Di 7"/11" Landscape, `DraggableScrollableSheet(0.45)` dari bawah memotong peta hingga tersisa celah sempit, alih-alih menjadi *side sheet* kiri; (4) Search bar memakai `MediaQuery.of(context).size.width * 0.9` (baris 758) meski sudah di dalam `LayoutBuilder`. |
| **QiblaPage** | `lib/presentation/views/qibla/qibla_page.dart:108-207, 254-393` | **Cukup** | **Kritis** | **Cukup** | **Bermasalah** | (1) Kolom vertikal non-scrollable dengan `FractionallySizedBox(widthFactor: 0.85)` di dalam `ConstrainedBox(maxWidth: 380, maxHeight: 380)` (baris 154–162). Di 7" Landscape (`sisa ~260–300dp`), `Positioned(top: -10)` ikon bintang Utara (`size: 57`, baris 316–340) bertabrakan dengan teks lokasi di atasnya dan rawan *overflow* saat `textScale > 1.0` atau *split-screen*; (2) Di 11" Landscape, kompas 380dp duduk sendirian di tengah tanpa layout 2 kolom info-kompas. |
| **TasbihPage** | `lib/presentation/views/tasbih/tasbih_page.dart:164-218, 225-393` | **Cukup** | **Kritis** | **Cukup** | **Bermasalah** | (1) Tinggi total isi kolom tetap `~496dp` (lingkaran `280` + gap `48` + gap `64` + pill + teks + padding 48) melebihi tinggi efektif 7" Landscape (`~480dp`), memaksa pengguna *scroll* pada layar *tap counter*; (2) Tombol `Reset` di pojok kanan atas (`top: 16, right: 16`, baris 377–391) terlalu jauh di 11" Landscape (`1200dp`) dan berisiko bertabrakan dengan pill target saat *split-screen*; (3) Positif: `_showTargetDialog` sudah membatasi `maxWidth: 480` (baris 167). |
| **SchedulePage** | `lib/presentation/views/schedule/schedule_page.dart:12-45` | **Cukup** | **Cukup** | **Cukup** | **Cukup** | `TabBar` dibatasi `maxWidth: 600` (baris 20), namun sama seperti `ToolsPage`, tab 2-baris (ikon di atas teks) memakan tinggi `~72dp` pada landscape; di tablet bisa dibuat segmen kompak (`SegmentedButton` / tab horizontal 1 baris `48dp`). |
| **PrayerPage** | `lib/presentation/views/prayer/prayer_page.dart:181-440, 660-946` | **Cukup** | **Kritis** | **Cukup** | **Bermasalah** | (1) `_showLocationBottomSheet` (`prayer_page.dart:660`) **tanpa `isScrollControlled: true` dan tanpa `constraints(maxWidth: 640)`**: di 7" Landscape (`tinggi 600dp`), modal default hanya `~337dp`, dan saat keyboard terbuka untuk mengetik di `TextField` (baris 720), area daftar kota terjepit hingga **overflow / tidak bisa memilih kota**; (2) Di 11" Landscape, 1 kolom `maxWidth: 760` menyisakan `440dp` ruang kosong padahal ideal untuk 2 kolom (Countdown + Tanggal di kiri, 8 jadwal di kanan). |
| **CalendarPage** | `lib/presentation/views/calendar/calendar_page.dart:145-344, 707-924` | **Cukup** | **Bermasalah** | **Cukup** | **Bermasalah** | (1) `_CalendarGrid` mengunci tinggi baris `height: 48` (baris 741) di lebar `768dp` → sel kalender berukuran `~109 × 48 dp` (**rasio gepeng 2.3:1**); (2) Di 7"/11" Landscape, kartu "Status Puasa Hari Ini", kalender, dan "Detail Tanggal Terpilih" ditumpuk vertikal sehingga user harus bolak-balik *scroll* saat mengetuk tanggal untuk membaca detail di bawahnya, padahal layout 2 panel kiri-kanan menyelesaikan masalah ini secara instan. |
| **SettingsPage** | `lib/presentation/views/settings/settings_page.dart:207-270, 488-544, 560-899, 965-1125` | **Cukup** | **Cukup** | **Cukup** | **Bermasalah** | (1) `_showAllBookmarks` (baris 212) dan `_showProfileActionsSheet` (baris 489) tidak memasang `constraints: BoxConstraints(maxWidth: 640)`; (2) Di 11" Landscape, 1 kolom `maxWidth: 800` membuat `Slider` ukuran huruf Arab (baris 1607) melar sepanjang `~736dp` dan menyisakan `400dp` ruang kosong; (3) `_ProfileSharePreviewPage` (baris 1014) 1 kolom tunggal. |
| **OnboardingPage** | `lib/presentation/views/onboarding/onboarding_page.dart:277-831` | **Bermasalah** | **Bermasalah** | **Bermasalah** | **Kritis** | **0 `ConstrainedBox(maxWidth: ...)` di seluruh 3 langkah!** Di 11" Landscape (`1280dp`): kotak hero masjid melar `1248 × 220 dp` (rasio 5.6:1!), tombol `FilledButton` melar `1248dp`, dua kartu preview tema Terang/Gelap melar `618 × 160 dp` gepeng, dan tombol "Sebelumnya"/"Selanjutnya" terpisah sejauh `1248dp`. Di 7" Landscape, `minHeight: constraints.maxHeight` (baris 354, 456, 711) dengan padding + hero `220dp` memaksa *scroll* agar tombol "Izinkan Akses Lokasi" terlihat. |
| **BackupBottomSheet** | `lib/presentation/views/backup/backup_bottom_sheet.dart:15-22, 95-222` | **Cukup** | **Bermasalah** | **Bermasalah** | **Bermasalah** | `showModalBottomSheet` tanpa `constraints: BoxConstraints(maxWidth: 640)`; melar penuh `1280dp` pada 11" Landscape dengan 2 tombol aksi Backup/Refresh masing-masing selebar `~610dp`! Memakai `MediaQuery.of(context)` penuh (baris 95) dan `ScaleTransition` dari tengah layar. |
| **BackupRestorePage** | `lib/presentation/views/backup/backup_restore_page.dart:116-452` | **Cukup** | **Bermasalah** | **Bermasalah** | **Bermasalah** | **0 `ConstrainedBox(maxWidth: ...)`** di `SliverToBoxAdapter` (baris 213). Kartu status, tombol Login Google (`minimumSize: Size(double.infinity, 52)`, baris 411), kartu Backup/Refresh, dan riwayat backup seluruhnya melar penuh `1248dp`. |
| **DatasetGatePage** | `lib/presentation/views/onboarding/dataset_gate_page.dart:1-10` | N/A | N/A | N/A | N/A | Stub kosong (`SizedBox.shrink()`), tidak dirender sebagai layar visual. |

---

## 5. Daftar Temuan Prioritas

### 5.1. Prioritas P0 — Kritis (Overflow, Clipping, Broken UX & State Loss)

1. **`NearestMosquePage` Summary Popup pasti *RenderFlex Overflow* di Tablet 7" Landscape**
   - **Bukti:** `lib/presentation/views/mosque/nearest_mosque_page.dart:1401-1513`
   - **Akar Masalah:** `Positioned(top: 100, left: 24, right: 24, bottom: 100)` mengurung `Card` dengan konten `Column` setinggi `~440dp` tanpa `SingleChildScrollView`. Di 7" Landscape (tinggi body `~500dp`), tinggi tersedia hanya `500 - 200 = 300dp`.
   - **Dampak:** Garis kuning-hitam *overflow* dan tombol "Selesai" terpotong keluar batas layar.
2. **`PrayerPage` Bottom Sheet Pilih Lokasi Terjepit Keyboard / *Overflow* di 7" Landscape**
   - **Bukti:** `lib/presentation/views/prayer/prayer_page.dart:660-946`
   - **Akar Masalah:** `showModalBottomSheet` tidak menyetel `isScrollControlled: true` maupun `constraints: BoxConstraints(maxWidth: 640)`. Tinggi modal dibatasi `9/16` (`~337dp` pada layar `600dp`), sementara di dalamnya ada header, `TextField` pencarian kota, `ListTile` Lokasi Terkini, dan `Expanded(ListView)`. Saat keyboard muncul (`~250–280dp`), area daftar kota kolaps.
   - **Dampak:** Pengguna tablet landscape tidak dapat mencari dan memilih kota secara normal.
3. **`ScaffoldWithNav` Remount `PageView` Saat Rotasi Tablet 7" & Salah Breakpoint M3**
   - **Bukti:** `lib/presentation/widgets/scaffold_with_nav.dart:194-315`
   - **Akar Masalah:** Breakpoint `constraints.maxWidth >= 720` melewatkan Tablet 7" Portrait (`600dp`), lalu ketika diputar ke Landscape (`960dp`) merender pohon `Scaffold` & `PageView` yang berbeda sehingga *state* semua tab hancur. Selain itu, geser horizontal `PageView` konflik dengan `TabBarView` & `FlutterMap`.
   - **Dampak:** UX terputus setiap kali rotasi atau *resize multi-window*, serta 7" Portrait menampilkan `NavigationBar` tanpa label yang renggang.
4. **`QiblaPage` Rawan Tumpang-Tindih & *Overflow* di 7" Landscape / *Split-Screen***
   - **Bukti:** `lib/presentation/views/qibla/qibla_page.dart:108-207, 254-393`
   - **Akar Masalah:** Layout 1 kolom non-scrollable dengan `FractionallySizedBox(widthFactor: 0.85)` (tanpa mempertimbangkan batas tinggi) dan elemen `Positioned(top: -10)` ikon bintang Utara (`size: 57`). Saat tinggi area kompas `< 280dp` (7" Landscape dalam `ToolsPage` atau *split-screen*), bintang Utara menabrak teks lokasi di atasnya dan bagian dalam kompas saling menindih.
5. **`TasbihPage` Terpaksa *Scroll* di 7" Landscape & Posisi Tombol Reset Tidak Ergonomis**
   - **Bukti:** `lib/presentation/views/tasbih/tasbih_page.dart:234-391`
   - **Akar Masalah:** Total tinggi konten tetap `~496dp` (lingkaran `280` + `SizedBox(48)` + `SizedBox(64)` + pill + teks + padding `48`) melampaui tinggi efektif `~480dp` di 7" Landscape. Tombol `Reset` dipaku di pojok kanan atas (`top: 16, right: 16`), jauh dari jangkauan di 11" Landscape dan rawan tumpang tindih saat layar sempit.
6. **`SurahDetailPage` Header Statis Memakan ~43% Tinggi Layar di 7" Landscape**
   - **Bukti:** `lib/presentation/views/quran/surah_detail_page.dart:397-418, 468-509`
   - **Akar Masalah:** `AppBar` + `_buildViewModeToggle` + `_buildBismillah` + `_buildSearchBar` berada di luar `ListView` (`~260dp` statis). Di 7" Landscape (`600dp`), ruang baca tersisa `~340dp` dan menyusut menjadi nyaris `0dp` ketika keyboard pencarian ayat terbuka.

### 5.2. Prioritas P1 — Tinggi (Stretched UI, Modal Tidak Terbatas, Inkonsistensi Navigasi & Layout Jump)

1. **Tiga Layar Utama Melar Penuh (`1248dp`) Tanpa `ConstrainedBox`:**
   - `OnboardingPage` (`onboarding_page.dart:282-305, 353-408, 455-580, 710-767`): Hero card, tombol aksi, dan preview tema gepeng & melar.
   - `SmartSearchPage` (`smart_search_page.dart:46-288`): Search bar, chip topik, dan kartu ayat tanpa batas lebar (baris teks >130 karakter).
   - `BackupRestorePage` (`backup_restore_page.dart:213-452`): Kartu status, tombol Google Login full-width, dan riwayat backup melar penuh.
2. **Komponen Dialog & BottomSheet Melar di Layar Lebar:**
   - `_showQariSelectionDialog` (`surah_detail_page.dart:674-686`) memakai `Dialog` + `CrossAxisAlignment.stretch` tanpa `maxWidth` → melebar hingga `~1200dp` di Pixel Tablet 11" Landscape!
   - `_showTajweedInfoDialog` (`surah_detail_page.dart:1283-1348`) tanpa `maxWidth`.
   - `BackupBottomSheet` (`backup_bottom_sheet.dart:16-21`), `_showAllBookmarks` (`settings_page.dart:212`), `_showProfileActionsSheet` (`settings_page.dart:489`), dan `_showLocationBottomSheet` (`prayer_page.dart:660`) seluruhnya belum menerapkan batas M3 `maxWidth: 640` (seharusnya diatur global via `AppTheme.bottomSheetTheme`).
3. **Banner Overlay Melar Penuh & Double Top Padding:**
   - `GlobalAdhanHandler` (`global_adhan_handler.dart:89-101`): merentang `left: 16, right: 16` (`1248dp`), menutupi `NavigationRail`, dan menggandakan padding atas (`MediaQuery.of(context).padding.top + 8` + `SafeArea`).
   - `_TopNotification` (`surah_detail_page.dart:2580-2669`): toast melar `1248dp` tanpa `maxWidth`.
4. **Kontrol Peta `NearestMosquePage` Tertutup Sheet di 11" Portrait:**
   - `nearest_mosque_page.dart:845-849`: `Positioned(right: 16, bottom: 130)` memakai angka statis `130`, sementara tinggi sheet minimum `0.12 × 1200dp ≈ 144dp` di 11" Portrait — tombol FAB lokasi ikut terpotong di belakang sheet.
5. **Shimmer *Layout Jump* di `QuranPage` & `SurahDetailPage`:**
   - `_QuranListShimmer` (`quran_page.dart:319-444`) dan `_SurahDetailShimmer` (`surah_detail_page.dart:2370-2499`) tidak memakai `ConstrainedBox` seperti state `data`, memicu lonjakan lebar dari `1200dp` ke `840/860dp`.
6. **Kurangnya `NavigationRail` Theme, `SafeArea`, dan *Extended Rail* di 11" Landscape:**
   - `app_theme.dart:20-38` belum mengatur `navigationRailTheme`, `bottomSheetTheme`, `dialogTheme`.
   - `scaffold_with_nav.dart:203-243` belum memakai `extended: width >= 1200` (M3 Large) dan `SafeArea`.
7. **Estimasi Scroll Ayat Meleset di Tablet:**
   - `surah_detail_page.dart:163`: `(index * 160.0)` terlalu tinggi untuk layar lebar (di mana kartu ayat lebih pendek karena teks membungkus lebih sedikit baris), sehingga *deep link* & *continue reading* melompat melewati ayat target.

### 5.3. Prioritas P2 — Menengah (Canonical Layout, Proporsi Visual & Polish Tablet)

1. **Tidak Ada Canonical *List-Detail* untuk Al-Qur'an (`>= 840dp`)**: Memanfaatkan 11" Landscape agar daftar 114 surah (`340–380dp`) berdampingan dengan isi surah (`Expanded`) tanpa kehilangan `NavigationRail`.
2. **Tidak Ada *Side Sheet* untuk Peta Masjid (`NearestMosquePage`, `>= 840dp`)**: Mengubah `DraggableScrollableSheet` bawah menjadi panel daftar/detail di sisi kiri (`360–400dp`) agar peta tampil lega 100% tinggi layar.
3. **Tidak Ada Tata Letak 2 Kolom (*Feed / Supporting Pane*) untuk Layar Utama di `>= 840dp`**:
   - `HomeScreen`: Bento/2 kolom (Sapaan + Terakhir Dibaca di kiri; Sholat Berikutnya + Ringkasan Progres di kanan).
   - `PrayerPage`: Countdown + Lokasi + Navigasi Tanggal di kiri; Daftar 8 Waktu Sholat di kanan.
   - `CalendarPage`: Grid Kalender (tinggi sel adaptif `56–64dp`, bukan `height: 48` gepeng di baris 741) di kiri; Status Hari Ini + Detail Tanggal Terpilih di kanan (bebas *scroll* di landscape).
   - `QiblaPage` & `TasbihPage`: Mode 2 kolom horizontal pada landscape / `height < 680`.
   - `SettingsPage`: Profil & Bookmark di kiri; Daftar Pengaturan di kanan (sehingga `Slider` font Arab tidak melar `736dp`).
4. **Optimalisasi *Reading Measure* Al-Qur'an**: Mempersempit area baca kartu ayat/mushaf dari `860dp` ke `680–740dp` (atau menambah margin/padding 24dp sesuai M3 Expanded/Large) agar panjang baris terjemahan ideal (`60–80` karakter/baris), dan memindahkan `Bismillah`/pencarian ke `SliverAppBar`/item pertama daftar agar ikut ter-scroll.
5. **Tab Bar Lebih Kompak di `ToolsPage` & `SchedulePage` pada Landscape**: Menggunakan `Tab` horizontal 1 baris (ikon + teks sejajar, tinggi `48dp`) atau `SegmentedButton` saat `width >= 600dp` untuk menghemat `~24–28dp` tinggi berharga di 7" Landscape.
6. **Dukungan Mouse/Keyboard & *Scrollbar***: Menambahkan `Scrollbar` pada daftar utama, mengganti `MediaQuery.of(context)` dengan `MediaQuery.sizeOf(context)`/`paddingOf(context)`, dan menghapus duplikasi cabang `kEnableTourGuide` di 6 layar.

---

## 6. Blueprint Rekomendasi Desain & Arsitektur Responsive Reusable

Untuk mengangkat aplikasi dari **Tier 3 (55/100)** menuju **Tier 2 Adaptive Optimized (>88/100)** secara bersih (Clean Architecture, OOP, MVVM, komponen reusable, dan TDD), berikut arsitektur yang direkomendasikan:

### 6.1. Sistem Breakpoint M3 Terpusat (*Single Source of Truth*)

Buat modul khusus `lib/core/responsive/window_size_class.dart` berbasis spesifikasi Material Design 3:

```dart
/// Kelas ukuran jendela mengikuti standar resmi Material Design 3.
enum WindowWidthClass {
  compact,  // < 600 dp  (Ponsel portrait, split-screen sempit)
  medium,   // 600..839  (Tablet 7" portrait, Tablet 10"-11" portrait)
  expanded, // 840..1199 (Tablet 7" landscape, Tablet 10" landscape)
  large,    // >= 1200   (Pixel Tablet 11" landscape 1280x800, desktop)
}

enum WindowHeightClass {
  compact,  // < 480 dp
  medium,   // 480..899 dp (7" landscape 600dp, 11" landscape 800dp)
  expanded, // >= 900 dp
}

class ResponsiveMetrics {
  final double width;
  final double height;
  final WindowWidthClass widthClass;
  final WindowHeightClass heightClass;

  const ResponsiveMetrics({
    required this.width,
    required this.height,
    required this.widthClass,
    required this.heightClass,
  });

  factory ResponsiveMetrics.fromSize(Size size) {
    final w = size.width;
    final h = size.height;
    return ResponsiveMetrics(
      width: w,
      height: h,
      widthClass: w >= 1200
          ? WindowWidthClass.large
          : w >= 840
              ? WindowWidthClass.expanded
              : w >= 600
                  ? WindowWidthClass.medium
                  : WindowWidthClass.compact,
      heightClass: h >= 900
          ? WindowHeightClass.expanded
          : h >= 480
              ? WindowHeightClass.medium
              : WindowHeightClass.compact,
    );
  }

  /// Gunakan NavigationRail mulai Medium (>= 600dp), extended pada Large (>= 1200dp).
  bool get useNavigationRail => widthClass != WindowWidthClass.compact;
  bool get useExtendedRail => widthClass == WindowWidthClass.large;

  /// Aktifkan 2 panel / 2 kolom mulai Expanded (>= 840dp).
  bool get useTwoPane => width >= 840;

  /// Mode tinggi ketat (mis. tablet 7" landscape 600dp) untuk mengompakkan spacing vertikal.
  bool get isShortHeight => height < 680;

  /// Margin tepi standar M3: 16dp (Compact) vs 24dp (Medium/Expanded/Large).
  double get pageMargin => widthClass == WindowWidthClass.compact ? 16 : 24;

  /// Gap antar panel standar M3.
  double get paneGap => 24;
}
```

### 6.2. Token Lebar Konten & Modal Global

Standarisasi seluruh angka `maxWidth` yang sebelumnya tersebar (10 angka berbeda) menjadi 4 token tetap di `lib/core/responsive/layout_tokens.dart`:

| Token | Nilai | Penggunaan |
| --- | :---: | --- |
| `LayoutTokens.maxFormWidth` | `520 dp` | `OnboardingPage`, kartu fokus (`TasbihPage`, preview share, form login). |
| `LayoutTokens.maxModalWidth` | `560 dp` (`Dialog`) / `640 dp` (`BottomSheet`) | Diatur global di `AppTheme` (`dialogTheme`, `bottomSheetTheme`) sesuai spesifikasi M3 Bottom Sheet `640dp`. |
| `LayoutTokens.maxReadingWidth` | `720 dp` | `SurahDetailPage` (Mode Ayat & Mushaf), `SmartSearchPage` hasil ayat, `BackupRestorePage` (1 kolom). |
| `LayoutTokens.maxContentWidth` | `1080 dp` | Container 2-kolom (`HomeScreen`, `PrayerPage`, `CalendarPage`, `SettingsPage`). |
| `LayoutTokens.listPaneWidth` | `340 – 380 dp` | Panel daftar kiri pada *List-Detail* (`QuranPage`, `NearestMosquePage` side sheet). |
| `LayoutTokens.maxBannerWidth` | `480 dp` | Floating banner `GlobalAdhanHandler` dan `_TopNotification` (ditempatkan `topCenter` atau `topRight`). |

### 6.3. Arsitektur Navigasi Adaptif Stabil (`AdaptiveScaffold`)

```mermaid
flowchart LR
    W["Ukuran Jendela (MediaQuery.sizeOf)"] --> C{"Lebar (dp)"}
    C -->|"< 600 dp (Compact)"| NB["Bottom NavigationBar (5 destinasi, label terlihat)"]
    C -->|"600–1199 dp (Medium & Expanded)"| NR["Collapsed NavigationRail (80 dp + SafeArea)"]
    C -->|">= 1200 dp (Large / Pixel Tablet 11 Landscape)"| ER["Extended NavigationRail (220–240 dp + Brand Header)"]
    NB --> BODY["Satu IndexedStack / Shared Body (Tanpa Remount!)"]
    NR --> BODY
    ER --> BODY
```

Perubahan arsitektural kunci pada `ScaffoldWithNav`:
1. **Satu pohon `Scaffold` tunggal + `IndexedStack` (bukan 2 `Scaffold` bercabang)** agar perpindahan antara `NavigationBar` (`< 600dp`), `NavigationRail` (`600–1199dp`), dan `Extended NavigationRail` (`>= 1200dp`) **tidak pernah me-remount halaman anak** dan tidak menghapus state saat rotasi atau *split-screen*.
2. **Hilangkan geser horizontal antar-tab top-level pada mode Rail** (atau pakai `IndexedStack` global) agar tidak berbenturan dengan `TabBarView` dan `FlutterMap`.
3. **Tambahkan `navigationRailTheme`, `bottomSheetTheme`, dan `dialogTheme` di `AppTheme`** (`lib/core/theme/app_theme.dart`) agar warna indikator, radius sudut, dan batas lebar modal (`maxWidth: 640` untuk bottom sheet, `560` untuk dialog) konsisten otomatis di seluruh aplikasi.

### 6.4. Blueprint Tata Letak Adaptif Per Fitur (7"–11")

1. **Al-Qur'an — Canonical *List-Detail* (`>= 840dp`):**
   ```mermaid
   flowchart LR
       RAIL["NavigationRail (80 / 240 dp)"] --- LIST["Panel Daftar 114 Surah + Search (340–380 dp)"]
       LIST --- DETAIL["Panel SurahDetailPage Embedded (Expanded, konten max 720 dp)"]
   ```
   - Pada `< 840dp` (Ponsel & Tablet 7"–11" Portrait): tetap 1 panel, mengetuk surah membuka `SurahDetailPage`.
   - Pada `>= 840dp` (Tablet 7" Landscape & 11" Landscape): `QuranPage` menampilkan daftar surah di kiri (dengan sorotan surah aktif) dan `SurahDetailPage(isEmbedded: true)` di kanan secara langsung.
   - Di dalam `SurahDetailPage`, gabungkan toggle mode, Bismillah, dan search bar ke dalam `CustomScrollView` (`SliverAppBar` / `SliverToBoxAdapter`) agar **ikut ter-scroll** saat membaca dan tidak memakan 43% tinggi layar di 7" Landscape.
   - Ganti `_scrollToAyah` berbasis `index * 160.0` dengan *key-based scrolling* (`Scrollable.ensureVisible` atau paket `scrollable_positioned_list` / estimasi adaptif) agar akurat di lebar layar mana pun.
2. **Masjid Terdekat (`NearestMosquePage`) — *Map + Side Sheet* (`>= 840dp`):**
   - Pada `< 840dp`: `DraggableScrollableSheet` bawah dipertahankan, namun posisi tombol zoom/recenter dibuat **dinamis mengikuti `AnimatedBuilder` `_sheetController`** (seperti watermark di baris 602–619) agar tidak pernah tertutup sheet di 11" Portrait.
   - Pada `>= 840dp`: ganti `DraggableScrollableSheet` dengan **panel kiri permanen (`360dp`)** yang memuat search bar + daftar/detail masjid, sementara `FlutterMap` mengisi 100% sisa kanan layar.
   - Bungkus `_showSummaryPopup` & `_showArrivalPopup` dalam `SafeArea` + `Center` + `SingleChildScrollView` (tanpa `top: 100, bottom: 100`) agar **bebas *overflow*** di 7" Landscape.
3. **Beranda (`HomeScreen`) — *Bento / 2-Column Grid* (`>= 840dp`):**
   - Bungkus dalam `ResponsiveContainer(maxWidth: 1080)`.
   - Di `>= 840dp`: Banner Jumat Berkah (full width), lalu 2 kolom seimbang: Kolom Kiri (`_HomeHeader` + `_ContinueReadingCard`) dan Kolom Kanan (`_NextPrayerHomeCard` + `_ProgressSummaryCard`).
4. **Jadwal Sholat (`PrayerPage`) & Kalender Puasa (`CalendarPage`) — *Supporting Pane* (`>= 840dp`):**
   - `PrayerPage`: Kolom Kiri (`360dp`: pemilih lokasi + `_NextPrayerCard` + `_DateNavigator`), Kolom Kanan (`Expanded`: kartu daftar 8 waktu sholat). Wajib menambahkan `isScrollControlled: true` + `maxHeight: 0.85` + `viewInsets.bottom` pada `_showLocationBottomSheet`.
   - `CalendarPage`: Kolom Kiri (`Expanded`: navigator bulan + legenda + `_CalendarGrid` dengan tinggi sel adaptif `52–60dp` atau rasio aspek terkendali), Kolom Kanan (`340–380dp`: `_TodayFastingCard` + `_SelectedDayDetail`). Pengguna langsung melihat detail tanggal terpilih tanpa menggulir.
5. **Kiblat (`QiblaPage`) & Tasbih (`TasbihPage`) — *Responsive Landscape Split*:**
   - Gunakan `LayoutBuilder` pada kedua layar. Bila `constraints.maxWidth >= 720 && constraints.maxHeight < 760` (atau `widthClass >= expanded`):
     - `QiblaPage`: `Row` — Kiri: jarak Ka'bah, akurasi, nama kota, tombol Kunci Arah; Kanan: kompas berdiameter `min(maxWidth * 0.45, maxHeight - 48).clamp(220, 400)` tanpa `top: -10` yang keluar batas kotak.
     - `TasbihPage`: `Row` — Kiri: badge Target, tombol Reset yang sejajar dan dekat jari, serta instruksi singkat; Kanan: lingkaran tasbih berdiameter dinamis `min(maxHeight - 64, 300).clamp(190, 300)` sehingga **zero-scroll di 7" Landscape**.
6. **Pengaturan (`SettingsPage`), `OnboardingPage`, `SmartSearchPage`, `BackupRestorePage`:**
   - `SettingsPage` (`>= 840dp`): 2 kolom (`Profil & Bookmark` di kiri `380dp`, `Pengaturan Aplikasi` di kanan `Expanded`).
   - `OnboardingPage`: bungkus seluruh step dalam `Center > ConstrainedBox(maxWidth: 560)` untuk Portrait dan layout 2 kolom (ilustrasi di kiri, teks + tombol aksi di kanan, `maxWidth: 880`) untuk Landscape (`width >= 840 && height < 720`) agar bebas *scroll* dan tidak melar.
   - `SmartSearchPage`: `ResponsiveContainer(maxWidth: 800)` untuk search bar & chips; hasil ayat menjadi 1 kolom `maxWidth: 760` (atau 2 kolom kartu pada `>= 1000dp`).
   - `BackupRestorePage`: `SliverToBoxAdapter` dibungkus `Center > ConstrainedBox(maxWidth: 720)` (atau 2 kolom pada `>= 960dp`: Status & Aksi di kiri, Riwayat Backup di kanan).

### 6.5. Rencana Eksekusi Bertahap (Roadmap Implementasi)

| Fase | Fokus Pekerjaan | Target Skor |
| --- | --- | :---: |
| **Fase 1 — Perbaikan Kritis (P0) & Pondasi Breakpoint** | (1) Buat `ResponsiveMetrics` & `LayoutTokens`; (2) Refaktor `ScaffoldWithNav` ke breakpoint M3 (`600` / `1200`), 1 `Scaffold` + `IndexedStack`, `SafeArea`, dan `AppTheme` modal/rail; (3) Perbaiki semua isu P0 (*overflow* `NearestMosquePage` popup & controls, keyboard/height `PrayerPage` sheet, `QiblaPage` & `TasbihPage` 7" landscape, `SurahDetailPage` scrollable header & dialog `maxWidth`). | **~78 / 100** |
| **Fase 2 — Eliminasi Stretched UI (P1)** | Batasi lebar `OnboardingPage`, `SmartSearchPage`, `BackupRestorePage`, `BackupBottomSheet`, `GlobalAdhanHandler`, `_TopNotification`, dan samakan lebar semua `_Shimmer` agar nol *layout jump*. Ganti `MediaQuery.of(context)` ke `sizeOf`/`paddingOf`. Hapus duplikasi cabang `kEnableTourGuide`. | **~86 / 100** |
| **Fase 3 — Canonical Layouts & Polish Tablet (P2)** | Implementasi *List-Detail* Al-Qur'an, *Side Sheet* Peta Masjid, 2 kolom untuk `HomeScreen`, `PrayerPage`, `CalendarPage`, `SettingsPage`, dan tab kompak `ToolsPage`/`SchedulePage`. Tambahkan `Scrollbar` dan *widget test* otomatis untuk 4 matriks viewport (`600×960`, `960×600`, `800×1280`, `1280×800`) menggunakan widget produksi. | **~94 / 100 (Tier 2 Penuh)** |

---

## 7. Daftar Sumber Primer

### 7.1. Dokumentasi Standar Resmi (Web)
1. **Material Design 3 — Applying Layout & Window Size Classes (Breakpoints):** `https://m3.material.io/foundations/layout/applying-layout/window-size-classes` (Compact `< 600dp`, Medium `600–839dp`, Expanded `840–1199dp`, Large `1200–1599dp`, Extra-large `>= 1600dp`; margin 24dp & spacer 24dp).
2. **Material Design 3 — Canonical Layouts (List-Detail, Feed, Supporting Pane):** `https://m3.material.io/foundations/layout/canonical-layouts/overview`
3. **Material Design 3 — Navigation Rail & Bottom Sheets Specifications:** `https://m3.material.io/components/navigation-rail/overview` dan `https://m3.material.io/components/bottom-sheets/specs` (batas lebar maksimal bottom sheet `640dp` dengan margin samping `56dp`).
4. **Material Design 3 — Typography Readability (Line Length):** `https://m3.material.io/styles/typography/applying-type` (40–60 karakter optimal, mitigasi hingga 120 karakter pada layar lebar).
5. **Flutter Official Docs — Adaptive and Responsive Design:** `https://docs.flutter.dev/ui/adaptive-responsive` (prinsip *available space*, `MediaQuery.sizeOf` vs `LayoutBuilder`, *Master-Detail*, menghindari *stretched lists*).
6. **Android Developers — Adaptive / Large Screen App Quality Guidelines (Tier 1, 2, 3) & Resizability (`sw600dp`):** `https://developer.android.com/docs/quality-guidelines/large-screen-app-quality` dan panduan spesifikasi Pixel Tablet 11" (`2560 × 1600 px @ 320 dpi` = `1280 × 800 dp`).

### 7.2. Berkas Kode Sumber Lokal yang Diaudit
- `android/app/src/main/AndroidManifest.xml:20-28`
- `android/app/build.gradle.kts:22-44`
- `ios/Runner/Info.plist:31-43`
- `lib/main.dart:10-55`
- `lib/core/theme/app_theme.dart:1-61`
- `lib/core/router/app_router.dart:1-138`
- `lib/core/constants/feature_flags.dart:1-6`
- `lib/presentation/widgets/scaffold_with_nav.dart:183-318`
- `lib/presentation/widgets/global_adhan_handler.dart:83-150`
- `lib/presentation/views/home/home_screen.dart:190-280, 326-505, 509-1098`
- `lib/presentation/views/quran/quran_page.dart:125-445, 514-673`
- `lib/presentation/views/quran/surah_detail_page.dart:158-173, 384-548, 661-846, 848-1034, 1272-1351, 1453-1606, 2104-2672`
- `lib/presentation/views/smart_search/smart_search_page.dart:34-291`
- `lib/presentation/views/tools/tools_page.dart:1-45`
- `lib/presentation/views/mosque/nearest_mosque_page.dart:544-1522`
- `lib/presentation/views/qibla/qibla_page.dart:19-213, 240-394`
- `lib/presentation/views/tasbih/tasbih_page.dart:87-218, 220-414`
- `lib/presentation/views/schedule/schedule_page.dart:1-46`
- `lib/presentation/views/prayer/prayer_page.dart:172-442, 652-948, 950-1197`
- `lib/presentation/views/calendar/calendar_page.dart:129-348, 707-924`
- `lib/presentation/views/settings/settings_page.dart:207-270, 335-545, 546-900, 965-1125, 1524-1813`
- `lib/presentation/views/onboarding/onboarding_page.dart:260-831`
- `lib/presentation/views/backup/backup_bottom_sheet.dart:14-222, 277-443`
- `lib/presentation/views/backup/backup_restore_page.dart:111-525`
- `lib/presentation/views/onboarding/dataset_gate_page.dart:1-10`
- `test/presentation/widgets/navigation_bar_test.dart:140-234`
