import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:path/path.dart' as p;

/// Tool sederhana untuk mengunduh file audio Qur'an dari API eksternal
/// dan menyimpannya ke dalam folder assets/audio/murottal.
///
/// Jalankan dari root project:
///   dart run bin/fetch_quran_audio.dart
///
/// PENTING:
/// - Ganti konfigurasi [baseUrlSurah] dan [baseUrlAyah] agar sesuai
///   dengan API audio yang kamu gunakan.
/// - Jika API membutuhkan API key / header khusus, tambahkan di [Dio] client
///   di bawah ini (jangan commit API key ke repository publik).
/// - Tool ini hanya menyiapkan file audio di folder assets, agar bisa
///   dibundel ke aplikasi dan diputar secara offline.

const int _minSurah = 1;
const int _maxSurah = 114;

/// Basis URL CDN untuk audio per surah (AlQuran Cloud / Islamic Network).
const String baseUrlSurah = 'https://cdn.islamic.network/quran/audio-surah';

/// Basis URL CDN untuk audio per ayat (menggunakan nomor ayat global 1-6236).
const String baseUrlAyah = 'https://cdn.islamic.network/quran/audio';

/// Bitrate default audio yang akan diunduh.
const int defaultBitrate = 128;

/// Edition/qari default yang digunakan, misalnya Mishary Alafasy.
const String defaultQariId = 'ar.alafasy';

/// Lokasi file metadata surah (jumlah ayat) relatif terhadap root project.
const String surahMetaRelativePath = 'assets/data/quran/v4/surahs.json';

Future<void> main(List<String> args) async {
  final dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 60),
    ),
  );

  // Tambahkan header/API key di sini jika diperlukan, misalnya:
  // dio.options.headers['Authorization'] = 'Bearer YOUR_TOKEN_HERE';

  final projectRoot = Directory.current.path;
  final audioDir = Directory(
    p.join(projectRoot, 'assets', 'audio', 'murottal'),
  );
  await audioDir.create(recursive: true);

  stdout.writeln('Target folder audio: ${audioDir.path}');

  // Muat metadata surah dari assets untuk mengetahui jumlah ayat & offset global.
  final ayahCounts = await _loadSurahAyahCounts(projectRoot);
  final surahOffsets = _buildSurahOffsets(ayahCounts);

  // Unduh audio per surah
  stdout.writeln('Mulai mengunduh audio per surah...');
  for (var surah = _minSurah; surah <= _maxSurah; surah++) {
    final ok = await _downloadSurahAudio(
      dio: dio,
      audioDir: audioDir,
      surahNumber: surah,
      qariId: defaultQariId,
    );
    if (!ok) {
      stdout.writeln('  -> Gagal mengunduh surah $surah (lihat log di atas).');
    }
  }

  // Contoh unduhan per ayat (opsional). Jika API-mu menyediakan audio per ayat,
  // set [maxAyahPerSurah] sesuai kebutuhan (atau gunakan metadata lain).
  // Secara default, bagian ini aman untuk dibiarkan, hanya akan mencoba
  // mengunduh dan jika gagal akan di-skip.
  stdout.writeln('Mulai mengunduh audio per ayat (opsional)...');
  for (var surah = _minSurah; surah <= _maxSurah; surah++) {
    final maxAyah = ayahCounts[surah] ?? 0;
    if (maxAyah == 0) {
      stdout.writeln(
        '  -> Melewati audio per ayat untuk surah $surah karena tidak ada info jumlah ayat.',
      );
      continue;
    }
    for (var ayah = 1; ayah <= maxAyah; ayah++) {
      final globalAyahNumber = (surahOffsets[surah] ?? 0) + ayah;
      final ok = await _downloadAyahAudio(
        dio: dio,
        audioDir: audioDir,
        surahNumber: surah,
        ayahNumber: ayah,
        globalAyahNumber: globalAyahNumber,
        qariId: defaultQariId,
      );
      if (!ok) {
        // Jika sudah gagal di ayat pertama untuk surah ini, kemungkinan
        // audio per ayat tidak tersedia atau terjadi error jaringan.
        if (ayah == 1) {
          stdout.writeln(
            '  -> Audio per ayat tidak tersedia atau gagal di ayat pertama untuk surah $surah. Menghentikan loop per-ayat untuk surah ini.',
          );
        }
        break;
      }
    }
  }

  stdout.writeln(
    'Selesai. Pastikan untuk menambahkan path assets/audio/murottal/ di pubspec.yaml (sudah kita lakukan di kode Flutter).',
  );
}

Future<Map<int, int>> _loadSurahAyahCounts(String projectRoot) async {
  final file = File(p.join(projectRoot, surahMetaRelativePath));
  if (!file.existsSync()) {
    stdout.writeln(
      'File metadata surah tidak ditemukan di ${file.path}. Audio per ayat akan dilewati.',
    );
    return {};
  }
  try {
    final raw = await file.readAsString();
    final List<dynamic> jsonList = jsonDecode(raw) as List<dynamic>;
    final result = <int, int>{};
    for (final entry in jsonList) {
      final map = entry as Map<String, dynamic>;
      final surahNumber = map['number'] as int;
      final ayahCount = map['number_of_ayahs'] as int;
      result[surahNumber] = ayahCount;
    }
    return result;
  } catch (e) {
    stdout.writeln(
      'Gagal membaca metadata surah dari ${file.path}: $e. Audio per ayat akan dilewati.',
    );
    return {};
  }
}

Map<int, int> _buildSurahOffsets(Map<int, int> ayahCounts) {
  final offsets = <int, int>{};
  var running = 0;
  for (var surah = _minSurah; surah <= _maxSurah; surah++) {
    offsets[surah] = running;
    final count = ayahCounts[surah];
    if (count != null) {
      running += count;
    }
  }
  return offsets;
}

Future<bool> _downloadSurahAudio({
  required Dio dio,
  required Directory audioDir,
  required int surahNumber,
  required String qariId,
}) async {
  final padded = surahNumber.toString().padLeft(3, '0');
  final url = _buildSurahUrl(qariId: qariId, surahNumber: surahNumber);
  final filePath = p.join(audioDir.path, 'surah_$padded.mp3');
  final file = File(filePath);

  if (await file.exists()) {
    stdout.writeln('Surah $surahNumber sudah ada, skip.');
    return true;
  }

  stdout.writeln('Mengunduh surah $surahNumber dari $url');
  try {
    final response = await dio.get<List<int>>(
      url,
      options: Options(responseType: ResponseType.bytes),
    );
    final bytes = response.data;
    if (bytes == null || bytes.isEmpty) {
      stdout.writeln('  -> Response kosong untuk surah $surahNumber');
      return false;
    }
    await file.writeAsBytes(bytes, flush: true);
    stdout.writeln('  -> Tersimpan: $filePath');
    return true;
  } catch (e) {
    stdout.writeln('  -> Error saat mengunduh surah $surahNumber: $e');
    return false;
  }
}

Future<bool> _downloadAyahAudio({
  required Dio dio,
  required Directory audioDir,
  required int surahNumber,
  required int ayahNumber,
  required int globalAyahNumber,
  required String qariId,
}) async {
  final surahPadded = surahNumber.toString().padLeft(3, '0');
  final ayahPadded = ayahNumber.toString().padLeft(3, '0');
  final url = _buildAyahUrl(qariId: qariId, globalAyahNumber: globalAyahNumber);
  final filePath = p.join(audioDir.path, 'ayah_${surahPadded}_$ayahPadded.mp3');
  final file = File(filePath);

  if (await file.exists()) {
    // Sudah pernah diunduh.
    return true;
  }

  try {
    final response = await dio.get<List<int>>(
      url,
      options: Options(responseType: ResponseType.bytes),
    );
    final bytes = response.data;
    if (bytes == null || bytes.isEmpty) {
      // Jika kosong, anggap tidak tersedia.
      return false;
    }
    await file.writeAsBytes(bytes, flush: true);
    stdout.writeln('  -> Ayat $surahNumber:$ayahNumber tersimpan: $filePath');
    return true;
  } catch (_) {
    // Jangan terlalu berisik di log untuk per ayat, cukup kembalikan false.
    return false;
  }
}

String _buildSurahUrl({required String qariId, required int surahNumber}) {
  // URL CDN: https://cdn.islamic.network/quran/audio-surah/{bitrate}/{edition}/{number}.mp3
  // Kita tetap menyimpan file lokal dengan nama surah_XXX.mp3 (XXX = padded).
  return '$baseUrlSurah/$defaultBitrate/$qariId/$surahNumber.mp3';
}

String _buildAyahUrl({required String qariId, required int globalAyahNumber}) {
  // URL CDN: https://cdn.islamic.network/quran/audio/{bitrate}/{edition}/{number}.mp3
  // di mana {number} adalah nomor ayat global 1-6236.
  return '$baseUrlAyah/$defaultBitrate/$qariId/$globalAyahNumber.mp3';
}
