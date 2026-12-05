import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:mengaji/core/constants/api_constants.dart';
import 'package:mengaji/core/utils/location_name_normalizer.dart';
import 'package:mengaji/domain/entities/prayer.dart';

/// Remote data source untuk mengambil jadwal sholat melalui VPS Gateway (dengan fallback ke API MyQuran).
class PrayerRemoteDataSource {
  static const String _vpsBaseUrl = kVpsSholatApiBaseUrl;
  static const String _fallbackBaseUrl = kPublicSholatApiBaseUrl;
  static const Duration _timeout = Duration(seconds: 10);

  final http.Client _client;

  PrayerRemoteDataSource({http.Client? client})
    : _client = client ?? http.Client();

  Future<http.Response> _getWithFallback(String relativePath) async {
    try {
      final vpsUri = Uri.parse('$_vpsBaseUrl$relativePath');
      final resp = await _client.get(vpsUri).timeout(_timeout);
      if (resp.statusCode == 200) {
        return resp;
      }
    } catch (_) {
      // Fallback ke API MyQuran publik
    }
    final fallbackUri = Uri.parse('$_fallbackBaseUrl$relativePath');
    return _client.get(fallbackUri).timeout(_timeout);
  }

  Future<List<PrayerLocation>> fetchLocations() async {
    final resp = await _getWithFallback('/kota/semua');
    if (resp.statusCode != 200) {
      throw Exception('Gagal memuat daftar kota (${resp.statusCode})');
    }
    final Map<String, dynamic> body =
        jsonDecode(resp.body) as Map<String, dynamic>;
    final List<dynamic> data = body['data'] as List<dynamic>;
    final locations = data
        .map((e) => _mapLocation(e as Map<String, dynamic>))
        .toList(growable: true);
    locations.sort((a, b) => a.name.compareTo(b.name));
    return locations;
  }

  Future<PrayerTimes> fetchPrayerTimes({
    required String cityId,
    required DateTime date,
  }) async {
    final y = date.year;
    final m = date.month;
    final d = date.day;
    final resp = await _getWithFallback('/jadwal/$cityId/$y/$m/$d');
    if (resp.statusCode != 200) {
      throw Exception('Gagal memuat jadwal sholat (${resp.statusCode})');
    }
    final Map<String, dynamic> body =
        jsonDecode(resp.body) as Map<String, dynamic>;
    final Map<String, dynamic> data = body['data'] as Map<String, dynamic>;
    final Map<String, dynamic> jadwal = data['jadwal'] as Map<String, dynamic>;
    final cityNameRaw = (data['lokasi'] as String?) ?? cityId;
    final cityName = normalizeLocationName(cityNameRaw);

    DateTime parseTime(String key) {
      final raw = jadwal[key] as String?;
      return _parseTime(date, raw);
    }

    return PrayerTimes(
      cityId: cityId,
      cityName: cityName,
      date: DateTime(date.year, date.month, date.day),
      imsak: parseTime('imsak'),
      subuh: parseTime('subuh'),
      terbit: parseTime('terbit'),
      dhuha: parseTime('dhuha'),
      dzuhur: parseTime('dzuhur'),
      ashar: parseTime('ashar'),
      maghrib: parseTime('maghrib'),
      isya: parseTime('isya'),
    );
  }

  Future<List<PrayerTimes>> fetchMonthlyPrayerTimes({
    required String cityId,
    required int year,
    required int month,
  }) async {
    final paddedMonth = month.toString().padLeft(2, '0');
    final resp = await _getWithFallback('/jadwal/$cityId/$year/$paddedMonth');
    if (resp.statusCode != 200) {
      throw Exception('Gagal memuat jadwal sholat bulanan (${resp.statusCode})');
    }
    final Map<String, dynamic> body =
        jsonDecode(resp.body) as Map<String, dynamic>;
    final Map<String, dynamic> data = body['data'] as Map<String, dynamic>;
    final cityNameRaw = (data['lokasi'] as String?) ?? cityId;
    final cityName = normalizeLocationName(cityNameRaw);
    final List<dynamic> jadwalList = (data['jadwal'] as List<dynamic>?) ?? [];

    final result = <PrayerTimes>[];
    for (final item in jadwalList) {
      final map = item as Map<String, dynamic>;
      final dateStr = map['date'] as String?;
      if (dateStr == null) continue;
      final parsedDate = DateTime.tryParse(dateStr);
      if (parsedDate == null) continue;

      DateTime parseTime(String key) {
        final raw = map[key] as String?;
        return _parseTime(parsedDate, raw);
      }

      result.add(
        PrayerTimes(
          cityId: cityId,
          cityName: cityName,
          date: DateTime(parsedDate.year, parsedDate.month, parsedDate.day),
          imsak: parseTime('imsak'),
          subuh: parseTime('subuh'),
          terbit: parseTime('terbit'),
          dhuha: parseTime('dhuha'),
          dzuhur: parseTime('dzuhur'),
          ashar: parseTime('ashar'),
          maghrib: parseTime('maghrib'),
          isya: parseTime('isya'),
        ),
      );
    }
    return result;
  }

  PrayerLocation _mapLocation(Map<String, dynamic> json) {
    final id = json['id'] as String? ?? '';
    final lokasi = json['lokasi'] as String? ?? id;
    return PrayerLocation(id: id, name: normalizeLocationName(lokasi));
  }

  DateTime _parseTime(DateTime date, String? value) {
    if (value == null || value.isEmpty) {
      return DateTime(date.year, date.month, date.day);
    }
    final parts = value.split(':');
    final hour = int.tryParse(parts[0]) ?? 0;
    final minute = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
    return DateTime(date.year, date.month, date.day, hour, minute);
  }
}
