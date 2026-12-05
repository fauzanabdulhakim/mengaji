# Audit dan Riset Mendalam: Warning Legacy Analyzer Plugin dan Deprecasi `package:flutter/material.dart`

- **Tanggal Audit:** 1 Desember 2026
- **Repositori:** `mengaji` (`v1.0.5+5`)
- **Lingkungan Lokal:** Flutter `3.50.1` (`channel stable`) · Dart `3.14.0` (`stable`) · Windows x64
- **Ruang Lingkup:** Audit *read-only* terhadap 2 kelompok diagnostik `flutter analyze` beserta verifikasi ke sumber primer (SDK lokal, *pub cache* lokal, repositori proyek, dan dokumentasi/repositori resmi Dart & Flutter).

---

## 1. Ringkasan Eksekutif

Hasil `flutter analyze --no-pub` pada proyek `mengaji` menghasilkan tepat **33 isu** (exit code `1`), dan **100% isu tersebut berasal hanya dari dua kelompok diagnostik** yang sedang diaudit — tidak ada error kompilasi maupun lint lain:

| No. | Kode Diagnostik | Tingkat | Jumlah | Akar Penyebab Utama |
| --- | --- | --- | ---: | --- |
| 1 | `analysis_options_deprecated_plugins` | `warning` | **1** | `analysis_options.yaml` (baris 31–32) mendaftarkan `custom_lint` di bawah blok lama `analyzer: plugins:`. Pada **Dart 3.13+** (aktif di Dart 3.14.0 lokal), sistem *legacy analyzer plugins* resmi dideprekasi. Selain itu, `custom_lint` sendiri telah **dihentikan (*discontinued* / diarsipkan Maret 2026)**, sementara `riverpod_lint` versi stabil terbaru (`3.2.0`) telah bermigrasi penuh ke sistem plugin baru (`analysis_server_plugin`), tetapi tertahan di versi pra-rilis `3.0.0-dev.4` akibat dependensi lama yang saling mengunci di `pubspec.yaml`/`pubspec.lock`. |
| 2 | `deprecated_member_use` | `info` | **32** | Mesin lokal menggunakan **Flutter `3.50.1` channel `stable`** (bukan `master`/`beta`). Mulai **Flutter 3.50** (PR `flutter/flutter#192957`), pustaka Material & Cupertino bawaan SDK (`package:flutter/material.dart` dan `package:flutter/cupertino.dart`) resmi dideprekasi (`after v3.47.0-0.0.pre`) sebagai bagian dari inisiatif *decoupling* menuju paket mandiri **`package:material_ui`** dan **`package:cupertino_ui`** di pub.dev. Sebanyak **23 file di `lib/`** dan **9 file di `test/`** masih mengimpor `package:flutter/material.dart`. |

**Implikasi penting untuk proyek `mengaji`:**
1. **Aplikasi tetap dapat dikompilasi dan berjalan normal saat ini** — `deprecated_member_use` masih berstatus `info` dan `analysis_options_deprecated_plugins` masih berstatus `warning` (namun `flutter analyze` keluar dengan kode `1` sehingga memengaruhi CI/CD yang ketat).
2. **Warning #1 jauh lebih aman dan mendesak untuk ditangani lebih dulu** karena sistem *legacy plugins* dijadwalkan dihapus di rilis Dart berikutnya, `custom_lint` sudah berstatus *archived/discontinued*, dan proyek ini ternyata memiliki **0 file** yang menggunakan *code generation* (`riverpod_annotation`, `json_annotation`, `mockito`).
3. **Warning #2 (`material_ui`) sudah masuk fase rilis stabil (`stable`), tetapi migrasi harus direncanakan secara terkoordinasi dengan dependensi UI pihak ketiga.** Meskipun `material_ui 1.12.0` sudah hadir secara transitif lewat `flutter_riverpod 3.5.0`, audit terhadap dependensi langsung menemukan **11 paket UI/helper** yang saat ini terkunci pada versi lama (`package:flutter/material.dart` / `cupertino.dart`), termasuk **`dynamic_color 1.9.0`** yang mengembalikan tipe `ColorScheme` lama secara langsung ke `lib/main.dart` (berisiko *compile-time type mismatch* jika tidak di-upgrade ke `^2.0.0` bersamaan) serta **`showcaseview 5.1.0`** dan **`flutter_map 8.3.2`** yang memerlukan `MaterialUiCompatibilityBridge` selama belum merilis versi berbasis `material_ui`.

---

## 2. Bukti Lingkungan & Audit Repositori

### 2.1. Versi SDK dan Lingkungan Lokal

Verifikasi langsung melalui `flutter --version`, `dart --version`, dan `where.exe flutter`:

```text
Flutter 3.50.1 • channel stable • https://github.com/flutter/flutter.git
Framework • revision ae9b586f34 (12 days ago) • 2026-11-18 17:01:07 -0800
Engine • hash 51379e6df48ea8ee7205623b90fe66491cad8df3 (revision 4d35714800) (13 days ago) • 2026-11-18 01:50:07.000Z
Tools • Dart 3.14.0 • DevTools 2.61.0
Dart SDK version: 3.14.0 (stable) (Wed Nov 4 16:28:39 2026 -0800) on "windows_x64"
```

- **Direktori instalasi Flutter SDK lokal:** `$FLUTTER_ROOT/`
- **Direktori Pub Cache aktif:** `$PUB_CACHE\hosted\pub.dev\` (terverifikasi dari `.dart_tool/package_config.json`)
- **Constraint SDK proyek (`pubspec.yaml` baris 21–22):** `sdk: ^3.12.0`

### 2.2. Hasil `flutter analyze --no-pub`

Eksekusi `flutter analyze --no-pub` pada repositori (waktu eksekusi 91,0 detik, exit code `1`) menghasilkan **33 isu**:

- **1 `warning` (`analysis_options_deprecated_plugins`):**
  - `analysis_options.yaml:31:3` — `Support for legacy plugins is deprecated, and will be removed in an upcoming version of Dart. See https://dart.dev/tools/analyzer-plugins for documentation regarding the new analyzer plugin system`
- **32 `info` (`deprecated_member_use`):**
  - Seluruhnya berbunyi: `'package:flutter/material.dart' is deprecated and shouldn't be used. Use package:material_ui/material_ui.dart instead. This feature was deprecated after v3.47.0-0.0.pre. Try replacing the use of the deprecated member with the replacement`
- **0 isu lain** (tidak ada `error`, tidak ada `warning`/`info` kategori lain).

### 2.3. Statistik & Daftar Lengkap File Terdampak `package:flutter/material.dart`

| Direktori | Total File `.dart` | Mengimpor `package:flutter/material.dart` | Persentase | Mengimpor `package:flutter/cupertino.dart` |
| --- | ---: | ---: | ---: | ---: |
| `lib/` | 70 | **23** | 32,9% | 0 |
| `test/` | 36 | **9** | 25,0% | 0 |
| **Total** | **106** | **32** | **30,2%** | **0** |

<details>
<summary>Daftar lengkap 23 file di <code>lib/</code> dan 9 file di <code>test/</code> yang memicu <code>deprecated_member_use</code></summary>

**File di `lib/` (23 file):**
1. `lib/main.dart:2:1`
2. `lib/core/router/app_router.dart:2:1`
3. `lib/core/theme/app_theme.dart:1:1`
4. `lib/presentation/viewmodels/settings_viewmodel.dart:1:1`
5. `lib/presentation/views/backup/backup_bottom_sheet.dart:4:1`
6. `lib/presentation/views/backup/backup_restore_page.dart:4:1`
7. `lib/presentation/views/calendar/calendar_page.dart:1:1`
8. `lib/presentation/views/home/home_screen.dart:3:1`
9. `lib/presentation/views/mosque/nearest_mosque_page.dart:4:1`
10. `lib/presentation/views/onboarding/dataset_gate_page.dart:1:1`
11. `lib/presentation/views/onboarding/onboarding_page.dart:1:1`
12. `lib/presentation/views/prayer/prayer_page.dart:3:1`
13. `lib/presentation/views/qibla/qibla_page.dart:3:1`
14. `lib/presentation/views/quran/quran_page.dart:1:1`
15. `lib/presentation/views/quran/surah_detail_page.dart:8:1`
16. `lib/presentation/views/schedule/schedule_page.dart:1:1`
17. `lib/presentation/views/settings/settings_page.dart:4:1`
18. `lib/presentation/views/smart_search/smart_search_page.dart:1:1`
19. `lib/presentation/views/tasbih/tasbih_page.dart:1:1`
20. `lib/presentation/views/tools/tools_page.dart:1:1`
21. `lib/presentation/widgets/circle_page_route.dart:1:1`
22. `lib/presentation/widgets/global_adhan_handler.dart:2:1`
23. `lib/presentation/widgets/scaffold_with_nav.dart:1:1`

**File di `test/` (9 file):**
1. `test/widget_test.dart:4:1`
2. `test/presentation/views/tasbih_page_test.dart:3:1`
3. `test/presentation/widgets/calendar_widgets_test.dart:3:1`
4. `test/presentation/widgets/exit_dialog_test.dart:3:1`
5. `test/presentation/widgets/navigation_bar_test.dart:4:1`
6. `test/presentation/widgets/prayer_time_widgets_test.dart:3:1`
7. `test/presentation/widgets/qibla_widgets_test.dart:5:1`
8. `test/presentation/widgets/quran_widgets_test.dart:3:1`
9. `test/presentation/widgets/settings_widgets_test.dart:3:1`

</details>

### 2.4. Potongan Konfigurasi Kunci di Repositori

**`analysis_options.yaml` (baris 10–33):**
```yaml
include: package:flutter_lints/flutter.yaml

analyzer:
  language:
    strict-casts: true
    strict-inference: true
    strict-raw-types: true
  errors:
    missing_required_param: warning
    missing_return: warning
    dead_code: info
  exclude:
    - build/**
    - "**/*.g.dart"
    - "**/*.freezed.dart"
    - android/**
    - ios/**
    - web/**
    - windows/**
    - macos/**
    - linux/**
  plugins:          # <-- Baris 31: memicu `analysis_options_deprecated_plugins`
    - custom_lint   # <-- Baris 32: satu-satunya plugin legacy yang terdaftar
```

**`pubspec.yaml` (bagian relevan pada `dependencies` & `dev_dependencies`):**
```yaml
environment:
  sdk: ^3.12.0

dependencies:
  flutter:
    sdk: flutter
  flutter_riverpod: ^3.0.3
  go_router: ^17.1.0
  dynamic_color: ^1.8.1
  google_fonts: ^8.0.1
  shimmer: ^3.0.0
  showcaseview: ^5.0.1
  cached_network_image: ^3.4.1
  flutter_map: ^8.2.2
  json_annotation:        # tanpa constraint versi
  riverpod_annotation:    # tanpa constraint versi
  flutter_lints: ^6.0.0   # catatan: tercatat di dependencies, bukan dev_dependencies

dev_dependencies:
  flutter_test:
    sdk: flutter
  mockito:                # tanpa constraint versi
  build_runner:           # tanpa constraint versi
  riverpod_generator:     # tanpa constraint versi
  custom_lint:            # tanpa constraint versi
  riverpod_lint:          # tanpa constraint versi
  json_serializable:      # tanpa constraint versi
```

**Perbandingan versi terpasang (`pubspec.lock`) vs terbaru (`flutter pub outdated`):**

| Paket | Jenis di `pubspec.lock` | Versi Terkunci | Resolvable Saat Ini | Latest (pub.dev) | Catatan |
| --- | --- | --- | --- | --- | --- |
| `custom_lint` | direct dev | `0.5.11` | `0.5.11` | `0.8.1` | Repo diarsipkan (Maret 2026) |
| `custom_lint_builder` | transitive | `0.5.14` | `0.5.14` | `0.8.1` | Ditarik oleh `riverpod_lint 3.0.0-dev.4` |
| `custom_lint_core` | transitive | `0.5.14` | `0.5.14` | `0.8.2` | Ditarik oleh `custom_lint_builder` & `riverpod_analyzer_utils` |
| `riverpod_lint` | direct dev | `3.0.0-dev.4` | `3.0.0-dev.4` | `3.2.0` | Mulai `3.1.0` memakai `analysis_server_plugin` |
| `riverpod_generator` | direct dev | `3.0.0-dev.11` | `3.0.0-dev.11` | `4.0.10` | 0 file pemakai di repo |
| `riverpod_annotation` | direct main | `3.0.0-dev.3` | `3.0.0-dev.3` | `4.0.8` | 0 file pemakai di repo |
| `flutter_riverpod` | direct main | `3.5.0` | `3.5.0` | `3.5.0` | Sudah menarik `material_ui 1.12.0` |
| `analyzer` | transitive dev | `6.4.1` | `6.4.1` | `14.7.0` | Terkunci `<7.0.0` oleh `custom_lint` & `riverpod_lint` lama |
| `analyzer_plugin` | transitive dev | `0.11.3` | `0.11.3` | `0.14.20` | Infrastruktur legacy analyzer plugin |
| `build_runner` | direct dev | `2.4.13` | `2.4.13` | `2.17.1` | Menarik `build_resolvers` & `build_runner_core` (*discontinued*) |
| `material_ui` | transitive | `1.12.0` | `1.12.0` | `1.12.0` | Ditarik oleh `flutter_riverpod 3.5.0` |
| `cupertino_ui` | transitive | `1.1.7` | `1.1.7` | `1.1.7` | Ditarik oleh `material_ui 1.12.0` |

---

## 3. Analisis Mendalam Warning #1: Legacy Analyzer Plugins (`analysis_options_deprecated_plugins`)

### 3.1. Penyebab Spesifik di Repositori `mengaji`

1. **Konfigurasi legacy di `analysis_options.yaml`:** Baris 31–32 mendaftarkan `custom_lint` di bawah kunci bersarang `analyzer: plugins:`.
2. **Rantai dependensi di `pubspec.lock` dan *pub cache* lokal:**
   - File `$PUB_CACHE\hosted\pub.dev\riverpod_lint-3.0.0-dev.4\pubspec.yaml` menunjukkan versi `riverpod_lint` yang terpasang adalah versi pra-rilis lama (`3.0.0-dev.4`) dengan syarat:
     - `analyzer: ">=6.0.0 <7.0.0"`
     - `analyzer_plugin: ^0.11.2`
     - `custom_lint_builder: ^0.5.2`
   - File `$PUB_CACHE\hosted\pub.dev\custom_lint-0.5.11\pubspec.yaml` mensyaratkan `analyzer: ">=5.12.0 <7.0.0"` dan `analyzer_plugin: ^0.11.0`.
   - Karena `custom_lint`, `riverpod_lint`, `riverpod_generator`, `riverpod_annotation`, `build_runner`, `json_serializable`, dan `mockito` dideklarasikan tanpa constraint versi di `pubspec.yaml`, solver pub saling mengunci seluruh grafik *dev dependencies* pada `analyzer 6.4.1` (sangat tertinggal dari `14.7.0`) dan `riverpod_lint 3.0.0-dev.4`.
3. **Temuan audit pemakaian *code generation* di proyek:**
   - Pemindaian seluruh 70 file di `lib/` dan 36 file di `test/` menemukan **0 file** yang mengimpor atau memakai `riverpod_annotation`, `@riverpod`, `json_annotation`, `@JsonSerializable`, `mockito`, `@GenerateMocks`, maupun file hasil generate `*.g.dart`.
   - Dengan demikian, paket `riverpod_generator`, `riverpod_annotation`, `build_runner`, `json_annotation`, `json_serializable`, dan `mockito` saat ini tidak aktif digunakan dalam kode produksi maupun tes, namun tetap menjadi faktor pengunci dependensi lama (termasuk memicu peringatan *discontinued* pada `build_resolvers` dan `build_runner_core` saat menjalankan `flutter pub outdated`).

### 3.2. Spesifikasi Sistem Baru Dart Analyzer Plugins (Sumber Primer Dart)

Berdasarkan dokumentasi resmi Dart (`dart.dev/tools/analyzer-plugins` dan katalog diagnostik `analysis_options_deprecated_plugins`):

1. **Lini masa resmi Dart SDK:**
   - **Dart 3.10** (bundel Flutter 3.38): Memperkenalkan sistem *analyzer plugin* generasi baru berbasis paket resmi **`package:analysis_server_plugin`**.
   - **Dart 3.13** (aktif pula di **Dart 3.14.0** pada mesin ini): Resmi **mendeprekasi sistem *legacy analyzer plugins*** dan memperkenalkan diagnostik `analysis_options_deprecated_plugins` untuk setiap konfigurasi yang masih menggunakan `analyzer: plugins:`.
   - **Rilis Dart mendatang:** Dukungan terhadap *legacy plugins* dijadwalkan untuk **dihapus sepenuhnya**.

2. **Perbedaan arsitektur dan konfigurasi:**
   - **Sistem Lama (*Legacy*, dideprekasi):**
     - Dikonfigurasi di bawah blok `analyzer: plugins:` (berbentuk daftar string, maksimal 1 plugin per file konfigurasi).
     - Membutuhkan *isolate*/proses terpisah per plugin dengan beban memori sangat tinggi (dokumentasi Dart bahkan mencatat rekomendasi RAM ≥ 16 GB) dan tidak terintegrasi mulus dengan `dart analyze`/`flutter analyze` sehingga dulu ekosistem membuat CLI terpisah seperti `dart run custom_lint`.
     ```yaml
     # LAMA — memicu analysis_options_deprecated_plugins
     analyzer:
       plugins:
         - custom_lint
     ```
   - **Sistem Baru (*Native Analyzer Plugins* berbasis `analysis_server_plugin`):**
     - Dikonfigurasi pada kunci **top-level `plugins:`** di `analysis_options.yaml` (berbentuk *map* dengan constraint versi pub.dev atau *path* lokal, mendukung banyak plugin secara native dan terintegrasi langsung dengan `dart analyze` / `flutter analyze`).
     - *Warning* dari plugin aktif secara default, sedangkan *lint rule* bersifat opt-in atau dapat diatur melalui sub-kunci `diagnostics:`.
     ```yaml
     # BARU — sistem analyzer plugin resmi Dart
     plugins:
       riverpod_lint: ^3.2.0
     ```

### 3.3. Status Resmi `custom_lint` dan `riverpod_lint`

- **`custom_lint` (`github.com/invertase/dart_custom_lint`):** Resmi **dihentikan (*discontinued*)** dan repositori GitHub-nya telah **diarsipkan (*read-only*) pada Maret 2026**. `custom_lint` tidak akan bermigrasi menjadi pembungkus permanen karena perannya sebagai *workaround* atas keterbatasan *legacy analyzer plugins* telah digantikan sepenuhnya oleh `package:analysis_server_plugin` dari tim Dart.
- **`riverpod_lint` (`github.com/rrousselGit/riverpod`, pub.dev):** Mulai versi **3.1.0** (PR `#4413` dan `#4628`; versi stabil terbaru saat ini **`3.2.0`**), `riverpod_lint` telah **menghapus ketergantungan pada `custom_lint` secara total** dan diimplementasikan langsung di atas `analysis_server_plugin`. Pengguna cukup menghapus `custom_lint` dari `pubspec.yaml` serta memindahkan deklarasi ke top-level `plugins:` di `analysis_options.yaml`.

---

## 4. Analisis Mendalam Warning #2: Deprecasi `package:flutter/material.dart` → `package:material_ui/material_ui.dart`

### 4.1. Bukti Langsung dari Source Code Flutter SDK Lokal

Verifikasi langsung terhadap instalasi SDK lokal (`$FLUTTER_ROOT/`):

1. **Anotasi `@Deprecated` di `packages/flutter/lib/material.dart` (baris 17–21):**
   ```dart
   @Deprecated(
     'Use package:material_ui/material_ui.dart instead. '
     'This feature was deprecated after v3.47.0-0.0.pre.',
   )
   library material;
   ```
   *(Anotasi identik menuju `package:cupertino_ui/cupertino_ui.dart` juga berada di `packages/flutter/lib/cupertino.dart` baris 20–24.)*

2. **Commit resmi di riwayat git SDK lokal:**
   - **Commit:** `b959896321daca7d94bcd56e7ea671ad1ae8c9ef`
   - **Judul:** `Deprecate design libraries (#192957)`
   - **Penulis:** Kate Lovett (`katelovett@google.com`), Co-authored-by Justin McCandless (`jmccandless@google.com`)
   - **Tanggal commit:** `2026-10-02 21:09:41 +0000`
   - **Tracking Issue Resmi:** `https://github.com/flutter/flutter/issues/172935`
   - **Ringkasan isi commit:** Menambahkan `@Deprecated` pada deklarasi `library material;` dan `library cupertino;` agar secara otomatis memicu aturan transformasi *data-driven fix* `replacedBy` yang sudah disiapkan pada `fix_material.yaml` dan `fix_cupertino.yaml`.

3. **Data-driven fix resmi di SDK lokal (`packages/flutter/lib/fix_data/fix_material/fix_material.yaml`, baris 29–35):**
   ```yaml
     # Part of https://github.com/flutter/flutter/issues/172935
     - title: 'Migrate from flutter/material.dart to material_ui/material_ui.dart.'
       date: 2026-07-08
       library: 'package:flutter/material.dart'
       changes:
         - kind: 'replacedBy'
           newLibrary: 'package:material_ui/material_ui.dart'
   ```

4. **Template proyek baru di SDK lokal (`packages/flutter_tools/templates/app/pubspec.yaml.tmpl`, baris 13 & 56):**
   Setiap proyek baru yang dibuat dengan `flutter create` pada Flutter 3.50.1 kini otomatis menambahkan:
   ```yaml
   dependencies:
     flutter:
       sdk: flutter
     material_ui: ^1.1.0
   ```

### 4.2. Mengapa Warning Ini Muncul di Mesin Ini?

Penting ditegaskan bahwa **warning ini BUKAN disebabkan oleh penggunaan channel eksperimental (`master`/`main` atau `beta`)**. Mesin lokal ini menjalankan rilis produksi resmi:
- **Flutter `3.50.1` · `channel stable`** (dirilis 18 November 2026).

Urutan tonggak resmi inisiatif *decoupling* pustaka desain Flutter (`flutter/flutter#172935`):
1. **Era Flutter 3.44 (*Code Freeze*):** Pengembangan aktif Material dan Cupertino di dalam `flutter/flutter` dibekukan (*frozen*) dan dipindahkan ke repositori resmi `flutter/packages`.
2. **Flutter 3.47 (*Opt-in* v1.0):** `package:material_ui` dan `package:cupertino_ui` v1.0.0 resmi dirilis di pub.dev sebagai paket mandiri (dengan kompatibilitas `flutter: ">=3.47.0"`). Label `after v3.47.0-0.0.pre` pada anotasi `@Deprecated` mengikuti konvensi penomoran versi deprecasi Flutter yang merujuk pada titik awal tersedianya pengganti resmi.
3. **Flutter 3.50 (*Formal Deprecation*, Stable):** Commit `#192957` masuk ke rilis stabil `3.50.x`. Impor `package:flutter/material.dart` dan `package:flutter/cupertino.dart` secara resmi ditandai `@Deprecated`, dan `flutter create` beralih ke `package:material_ui` secara default.

**Alasan strategis *decoupling* dari tim Flutter:**
- **Siklus rilis independen:** Perbaikan bug, dukungan Material 3 Expressive, dan komponen baru tidak lagi terikat jadwal rilis kuartalan Flutter SDK (paket `material_ui` telah melaju cepat hingga `1.12.0` dengan tambahan komponen seperti `MaterialShapes`, `Springs`, dan varian Material 3 Expressive).
- **Mengurangi friksi upgrade SDK:** Aplikasi dapat memperbarui *engine*/keamanan Flutter SDK tanpa terpaksa menerima perubahan perilaku widget UI secara bersamaan.
- **Core framework yang *style-neutral*:** Memisahkan lapisan desain dari fondasi `widgets`/`rendering`.

### 4.3. Status `material_ui` dan Kesiapan Ekosistem pada Proyek `mengaji`

Hasil audit *pub cache* lokal (`$PUB_CACHE\hosted\pub.dev\material_ui-1.12.0\`) dan pemindaian langsung kode sumber seluruh dependensi utama di `.dart_tool/package_config.json`:

1. **`material_ui` sudah tersedia dan matang:**
   - Versi **`material_ui 1.12.0`** (beserta **`cupertino_ui 1.1.7`**) **sudah terunduh dan terkunci di `pubspec.lock`** proyek `mengaji` sebagai *transitive dependency* dari `flutter_riverpod 3.5.0`.
   - Syarat SDK `material_ui 1.12.0` (`pubspec.yaml`): `sdk: ^3.13.0`, `flutter: ">=3.47.0"`. (Catatan: `pubspec.yaml` proyek `mengaji` saat ini menulis `sdk: ^3.12.0`, sehingga untuk memakai `material_ui ^1.12.0` secara langsung perlu kompatibilitas `sdk` yang sesuai atau versi `^1.1.0` sesuai template `flutter create`.)
   - **Uji *dry-run* tooling migrasi (`dart fix --dry-run`):** Terverifikasi mengusulkan **62 perbaikan di 33 file** (32 perbaikan `deprecated_member_use` untuk mengganti impor, 28 perbaikan `directives_ordering` karena urutan alfabetis `package:material_ui/...` bergeser di bawah `package:flutter/...`, dan 1 perbaikan `missing_dependency` pada `pubspec.yaml`).

2. **Peta Kesiapan Dependensi Pihak Ketiga di `mengaji` (Temuan Kritis):**

   Karena tipe Dart bersifat *nominal* (ketat berdasarkan lokasi pustaka), `ColorScheme` / `ThemeData` / `MaterialLocalizations` dari `package:material_ui/material_ui.dart` adalah **tipe berbeda** dari yang berasal dari `package:flutter/material.dart`. Berikut hasil pemindaian langsung terhadap seluruh 12 *direct main dependencies* yang menyentuh Material/Cupertino di proyek ini:

   | Paket | Versi Terkunci | Impor di Versi Terkunci | Pemakaian di `lib/` | Versi Latest (pub.dev) | Status Migrasi & Dampak di `mengaji` |
   | --- | --- | --- | --- | --- | --- |
   | `flutter_riverpod` | `3.5.0` | **`material_ui`** | Luas (seluruh app) | `3.5.0` | **Sudah siap** (penarik transitif `material_ui 1.12.0`). |
   | `dynamic_color` | `1.9.0` | `flutter/material.dart` | `lib/main.dart` | `2.1.0` (**`material_ui`**) | **KRITIS (Compile-time):** `DynamicColorBuilder` meneruskan `ColorScheme?` langsung ke `AppTheme.light(lightDynamic)` & `AppTheme.dark(darkDynamic)`. Wajib di-upgrade ke `^2.0.0` saat `lib/` bermigrasi, jika tidak akan gagal kompilasi karena beda tipe `ColorScheme`. |
   | `go_router` | `17.5.0` | `flutter/material.dart`, `cupertino.dart` | 2 file (`app_router.dart`, `onboarding_page.dart`) | `18.1.5` (**`material_ui`**) | **Siap via major upgrade (`^18.0.0`):** `17.5.0` memakai `MaterialPage` / halaman transisi legacy. |
   | `google_fonts` | `8.2.1` | `flutter/material.dart` | 1 file (`tasbih_page.dart`) | `9.0.0` (**`material_ui`**) | **Siap via major upgrade (`^9.0.0`):** Mengembalikan `TextStyle` / `TextTheme` berbasis `material_ui`. |
   | `shimmer` | `3.0.0` | `flutter/material.dart` | 5 halaman UI | `4.0.0` (**`material_ui`**) | **Siap via major upgrade (`^4.0.0`):** Versi 4.0.0 telah bermigrasi ke `material_ui`. |
   | `showcaseview` | `5.1.0` | `flutter/material.dart`, `cupertino.dart` | **6 halaman UI** | `5.1.0` (belum ada rilis baru di `pub outdated`) | **Belum bermigrasi:** Membutuhkan `MaterialUiCompatibilityBridge` jika aplikasi bermigrasi sebelum `showcaseview` merilis versi berbasis `material_ui`. |
   | `flutter_map` | `8.3.2` | `flutter/material.dart` | 1 file (`nearest_mosque_page.dart`) | `8.3.2` (belum ada rilis baru di `pub outdated`) | **Belum bermigrasi:** Membutuhkan `MaterialUiCompatibilityBridge` (atau verifikasi apakah hanya memakai `widgets`/`Colors` non-context). |
   | `audio_service` | `0.18.19` | `flutter/material.dart` | 1 file (`adhan_audio_service.dart`) | `0.18.19` | Hanya layanan latar belakang audio; risiko UI rendah, tetap perlu verifikasi saat migrasi. |
   | `google_sign_in` | `6.3.0` | `flutter/material.dart` | 1 file (`google_auth_service.dart`) | `7.2.0` | Layanan autentikasi; major upgrade 7.x punya *breaking API changes* tersendiri. |
   | `home_widget` | `0.9.4` | `flutter/cupertino.dart` | 1 file (`home_progress_widget_service.dart`) | `0.10.0` | Pemakaian di service non-UI; risiko rendah. |
   | `cached_network_image` | `3.4.1` | `flutter/material.dart` | **0 file** | `4.0.7` | Tidak digunakan di `lib/`/`test/` saat ini. |
   | `scrollable_positioned_list` | `0.3.8` | `flutter/material.dart` | **0 file** | `0.3.8` | Tidak digunakan di `lib/`/`test/` saat ini. |

3. **Peran dan Batasan `MaterialUiCompatibilityBridge` (Sumber Primer `material_ui-1.12.0/lib/src/migration_utility.dart`):**
   - `MaterialUiCompatibilityBridge` adalah widget bawaan `package:material_ui` yang memetakan `modern.ThemeData` ke `legacy.ThemeData` serta menyuntikkan `legacy.Localizations.override` agar subtree paket pihak ketiga (seperti `showcaseview` dan `flutter_map`) yang memanggil `Theme.of(context)` / `MaterialLocalizations.of(context)` versi lama tidak *crash* saat runtime.
   - **Batasan penting:**
     1. Bridge hanya menyelesaikan *runtime context lookup* (`Theme.of`, `MaterialLocalizations.of`), **bukan** *compile-time type mismatch* pada argumen/nilai balik seperti `DynamicColorBuilder` (`dynamic_color 1.9.0`).
     2. Kelas `MaterialUiCompatibilityBridge` sendiri **sengaja diberi anotasi `@Deprecated`** (`temporary migration utility`), sehingga pemakaiannya di `MaterialApp.builder` tetap memerlukan komentar `// ignore: deprecated_member_use` sampai semua paket pihak ketiga selesai bermigrasi.

---

## 5. Rekomendasi Tindak Lanjut & Opsi Strategis

> **Catatan:** Sesuai ruang lingkup audit, tidak ada satu pun file kode sumber atau konfigurasi repositori yang diubah. Daftar di bawah adalah peta opsi keputusan bagi tim/maintainer.

### 5.1. Strategi untuk Warning #1 (`analysis_options_deprecated_plugins`)

| Opsi | Ringkasan Tindakan Konseptual | Pro | Kontra / Risiko |
| --- | --- | --- | --- |
| **Opsi 1A (Direkomendasikan — Jangka Pendek & Panjang): Hapus `custom_lint` + Migrasi `riverpod_lint` ke `analysis_server_plugin` (atau bersihkan dev_deps codegen tak terpakai)** | 1) Hapus `custom_lint` dari `pubspec.yaml` dan blok `analyzer: plugins:` dari `analysis_options.yaml`.<br>2) Evaluasi penghapusan paket codegen yang 0 pemakai (`riverpod_generator`, `riverpod_annotation`, `build_runner`, `json_annotation`, `json_serializable`, `mockito`) — atau perbarui semuanya ke rilis stabil terbaru (`riverpod_lint: ^3.2.0`) agar `analyzer` lepas dari kunci `6.4.1`.<br>3) Jika tetap menginginkan lint Riverpod, aktifkan melalui kunci top-level `plugins:` (`riverpod_lint: ^3.2.0`) di `analysis_options.yaml`. | - Menghilangkan warning `analysis_options_deprecated_plugins` secara permanen.<br>- Membuang paket yang sudah *discontinued/archived* (`custom_lint`, `build_resolvers`, `build_runner_core`).<br>- Membuka kunci `analyzer` dari `6.4.1` ke versi modern dan mempercepat analisis IDE/CI.<br>- Risiko regresi ke kode aplikasi (`lib/`) sangat kecil (nol perubahan logika bisnis). | - Jika `riverpod_lint ^3.2.0` diaktifkan via sistem baru, mungkin muncul temuan lint Riverpod baru yang sebelumnya tidak aktif saat `custom_lint` tertinggal.<br>- Jika paket codegen sengaja disiapkan untuk fitur mendatang, cukup upgrade versinya alih-alih menghapus. |
| **Opsi 1B (Darurat Sementara): Suppress warning di `analysis_options.yaml`** | Menambahkan `analysis_options_deprecated_plugins: ignore` di bawah `analyzer: errors:`. | - Nol perubahan dependensi, sangat cepat. | - **Hanya menunda masalah:** Saat rilis Dart berikutnya menghapus dukungan *legacy plugins*, `custom_lint` akan berhenti total atau menyebabkan kegagalan analyzer.<br>- `analyzer` tetap terkunci di `6.4.1`. |

### 5.2. Strategi untuk Warning #2 (`package:flutter/material.dart` → `package:material_ui/material_ui.dart`)

| Opsi | Ringkasan Tindakan Konseptual | Pro | Kontra / Risiko |
| --- | --- | --- | --- |
| **Opsi 2A (Direkomendasikan — Jangka Menengah/Panjang): Migrasi Terencana ke `package:material_ui`** | 1) Naikkan dependensi yang sudah mendukung `material_ui` dan bersinggungan tipe secara langsung: **`dynamic_color ^2.1.0`** (wajib untuk `ColorScheme`), **`go_router ^18.1.5`**, **`google_fonts ^9.0.0`**, **`shimmer ^4.0.0`** (dan hapus `cached_network_image` / `scrollable_positioned_list` jika memang tidak dipakai).<br>2) Tambahkan `material_ui` secara eksplisit di `pubspec.yaml` (dan sesuaikan `environment.sdk` bila perlu).<br>3) Jalankan migrasi impor otomatis (`dart fix --apply --code=migrate_design_widgets` atau `dart fix --apply`) untuk 32 file di `lib/` & `test/`.<br>4) Pasang `MaterialUiCompatibilityBridge` di `MaterialApp.router(builder: ...)` di `lib/main.dart` (bersama `GlobalAdhanHandler`) selama `showcaseview` dan `flutter_map` belum bermigrasi, lalu uji penuh seluruh 36 file tes dan alur UI (khususnya tema dinamis, showcase onboarding/tutorial, peta masjid, dan navigasi). | - Nol warning `deprecated_member_use` dari seluruh 32 file.<br>- Sejalan penuh dengan standar Flutter 3.50+ (`stable`) dan mendapatkan pembaruan Material 3 Expressive serta perbaikan bug mingguan di `material_ui`.<br>- Menghindari utang teknis besar sebelum `package:flutter/material.dart` dihapus di rilis Flutter mendatang. | - Memerlukan upgrade *major version* pada 4 paket pihak ketiga (`dynamic_color` 2.x, `go_router` 18.x, `google_fonts` 9.x, `shimmer` 4.x) yang perlu verifikasi *breaking changes* masing-masing.<br>- Tetap membutuhkan `MaterialUiCompatibilityBridge` sementara (dengan `// ignore: deprecated_member_use`) untuk `showcaseview` & `flutter_map`. |
| **Opsi 2B (Jangka Pendek — Tahan Sementara): Tetap di `package:flutter/material.dart` hingga `showcaseview` & `flutter_map` merilis versi `material_ui`** | Biarkan kode `lib/` dan `test/` tetap memakai `package:flutter/material.dart` (opsional: pin versi Flutter SDK di tim/CI atau terima `info` sementara; hindari menyembunyikan `deprecated_member_use` secara global karena akan menutupi deprecasi API lain). | - Nol risiko regresi UI/runtime dan nol beban upgrade major pihak ketiga saat ini.<br>- Aplikasi tetap terkompilasi dan berjalan penuh di Flutter 3.50.1. | - `flutter analyze` tetap melaporkan 32 `info` (exit code `1`), mengganggu sinyal *clean analyze* di CI/CD.<br>- Tidak menerima pembaruan/perbaikan bug baru pada komponen Material (pustaka in-framework sudah *frozen*). |

### 5.3. Urutan Eksekusi yang Disarankan (Jika Tim Memutuskan Menindaklanjuti)

1. **Fase 1 (Risiko rendah, dampak cepat):** Selesaikan **Warning #1** (Opsi 1A) dalam 1 PR terpisah — hapus `custom_lint`, bersihkan/perbarui `riverpod_lint` ke sistem `plugins:` top-level (`analysis_server_plugin`), dan audit paket codegen yang tidak digunakan.
2. **Fase 2 (Terisolasi, butuh pengujian UI menyeluruh):** Jalankan **Warning #2** (Opsi 2A) dalam PR tersendiri — upgrade major `dynamic_color`, `go_router`, `google_fonts`, `shimmer`, jalankan `dart fix` untuk 32 file, bungkus `MaterialUiCompatibilityBridge` untuk `showcaseview` & `flutter_map`, lalu jalankan `flutter analyze` dan `flutter test` + uji manual perangkat.

---

## 6. Daftar Sumber Primer

### 6.1. Sumber Primer Lokal (SDK, Pub Cache, dan Repositori)

- **Flutter SDK (`3.50.1 stable`, commit `ae9b586f34`):**
  - `$FLUTTER_ROOT/packages/flutter/lib/material.dart` (L17–L21) — Anotasi `@Deprecated` untuk `library material;` (`after v3.47.0-0.0.pre`).
  - `$FLUTTER_ROOT/packages/flutter/lib/cupertino.dart` (L20–L24) — Anotasi `@Deprecated` untuk `library cupertino;`.
  - `$FLUTTER_ROOT/packages/flutter/lib/fix_data/fix_material/fix_material.yaml` (L29–L35) — Definisi *data-driven fix* `replacedBy` menuju `package:material_ui/material_ui.dart`.
  - `$FLUTTER_ROOT/packages/flutter/lib/fix_data/fix_cupertino.yaml` (L21–L27) — Definisi *data-driven fix* menuju `package:cupertino_ui/cupertino_ui.dart`.
  - `$FLUTTER_ROOT/packages/flutter_tools/templates/app/pubspec.yaml.tmpl` (L10–L57) — Template `flutter create` yang menyertakan `material_ui: ^1.1.0` secara default.
  - Riwayat git SDK lokal: commit `b959896321daca7d94bcd56e7ea671ad1ae8c9ef` (*Deprecate design libraries (#192957)*, 2 Oktober 2026).
- **Pub Cache (`$PUB_CACHE/hosted/pub.dev/`):**
  - `material_ui-1.12.0/README.md` — Panduan migrasi resmi `material_ui` (`dart fix --apply --code=migrate_design_widgets`, localizations, dan `MaterialUiCompatibilityBridge`).
  - `material_ui-1.12.0/pubspec.yaml` — Metadata dan constraint SDK (`sdk: ^3.13.0`, `flutter: ">=3.47.0"`).
  - `material_ui-1.12.0/CHANGELOG.md` — Riwayat rilis `material_ui` hingga `1.12.0`.
  - `material_ui-1.12.0/lib/src/migration_utility.dart` (L10–L115) — Implementasi dan dokumentasi `MaterialUiCompatibilityBridge`.
  - `riverpod_lint-3.0.0-dev.4/pubspec.yaml` — Bukti ketergantungan `riverpod_lint 3.0.0-dev.4` pada `custom_lint_builder ^0.5.2` dan `analyzer >=6.0.0 <7.0.0`.
  - `custom_lint-0.5.11/pubspec.yaml` — Bukti ketergantungan `custom_lint 0.5.11` pada `analyzer >=5.12.0 <7.0.0` dan `analyzer_plugin ^0.11.0`.
- **Repositori Proyek `mengaji`:**
  - [analysis_options.yaml](file:///D:/Data/Flutter/mengaji/analysis_options.yaml#L1-L47)
  - [pubspec.yaml](file:///D:/Data/Flutter/mengaji/pubspec.yaml#L1-L208)
  - [pubspec.lock](file:///D:/Data/Flutter/mengaji/pubspec.lock)
  - [main.dart](file:///D:/Data/Flutter/mengaji/lib/main.dart#L1-L46)
  - [app_theme.dart](file:///D:/Data/Flutter/mengaji/lib/core/theme/app_theme.dart#L1-L61)
  - [app_router.dart](file:///D:/Data/Flutter/mengaji/lib/core/router/app_router.dart#L1-L138)

### 6.2. Sumber Primer Resmi (Dokumentasi, Repositori, dan Pub.dev)

- **Dart Analyzer Plugins & Deprecasi Legacy Plugins:**
  - Dokumentasi resmi Dart Analyzer Plugins: <https://dart.dev/tools/analyzer-plugins>
  - Katalog diagnostik resmi Dart (`analysis_options_deprecated_plugins`): <https://dart.dev/tools/diagnostics/analysis_options_deprecated_plugins>
  - Paket resmi sistem plugin baru: <https://pub.dev/packages/analysis_server_plugin>
  - Repositori `custom_lint` (diarsipkan / *read-only* Maret 2026): <https://github.com/invertase/dart_custom_lint>
  - Paket & Changelog `riverpod_lint` (migrasi ke `analysis_server_plugin` sejak v3.1.0, terbaru v3.2.0): <https://pub.dev/packages/riverpod_lint/changelog> dan repositori <https://github.com/rrousselGit/riverpod> (PR `#4413`, `#4628`)
- **Flutter Decoupling Material & Cupertino (`material_ui` / `cupertino_ui`):**
  - Tracking Issue resmi Flutter: <https://github.com/flutter/flutter/issues/172935>
  - PR resmi deprecasi design libraries (`#192957`): <https://github.com/flutter/flutter/pull/192957>
  - Paket resmi `material_ui` di pub.dev & `flutter/packages`: <https://pub.dev/packages/material_ui> dan <https://github.com/flutter/packages/tree/main/packages/material_ui>
  - Paket resmi `cupertino_ui` di pub.dev: <https://pub.dev/packages/cupertino_ui>
  - Dokumentasi resmi Breaking Changes & Migrasi Flutter: <https://docs.flutter.dev/release/breaking-changes> dan <https://docs.flutter.dev/release/breaking-changes/material-ui-and-cupertino-ui>
  - Status paket pihak ketiga terkait di pub.dev:
    - <https://pub.dev/packages/dynamic_color> (v2.0.0+ migrasi ke `material_ui`)
    - <https://pub.dev/packages/go_router> (v18.0.0+ migrasi ke `material_ui`/`cupertino_ui`)
    - <https://pub.dev/packages/google_fonts> (v9.0.0+ migrasi ke `material_ui`)
    - <https://pub.dev/packages/shimmer> (v4.0.0+ migrasi ke `material_ui`)
