import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:mengaji/core/constants/api_constants.dart';
import 'package:mengaji/domain/entities/mosque.dart';

class MosqueRepository {
  final http.Client _client;

  MosqueRepository({http.Client? client}) : _client = client ?? http.Client();

  // Menggunakan VPS Geohash Caching Proxy terlebih dahulu, lalu fallback ke Overpass API Mirrors
  static const List<String> _baseUrls = [
    kVpsMosquesApiUrl, // Primary: VPS Geohash Caching Gateway (zhntopup.com/mengaji)
    'https://overpass.kumi.systems/api/interpreter', // Mirror 1
    'https://overpass-api.de/api/interpreter', // Mirror 2
    'https://maps.mail.ru/osm/tools/overpass/api/interpreter', // Mirror 3
  ];

  Future<List<Mosque>> getNearbyMosques({
    required double lat,
    required double lng,
    int radius = 3000, // 3km radius
  }) async {
    // Query Overpass untuk fallback langsung jika VPS tidak terjangkau
    final query =
        '''
      [out:json][timeout:25];
      (
        node["amenity"="place_of_worship"]["religion"="muslim"](around:$radius,$lat,$lng);
        way["amenity"="place_of_worship"]["religion"="muslim"](around:$radius,$lat,$lng);
      );
      out center;
    ''';

    Exception? lastException;

    // Coba VPS Gateway terlebih dahulu, lalu fallback ke setiap server Overpass secara berurutan
    for (final baseUrl in _baseUrls) {
      try {
        final Uri requestUri = baseUrl == kVpsMosquesApiUrl
            ? Uri.parse('$baseUrl?lat=$lat&lng=$lng&radius=$radius')
            : Uri.parse('$baseUrl?data=${Uri.encodeQueryComponent(query)}');

        final response = await _client
            .get(
              requestUri,
              headers: {'User-Agent': 'MengajiApp/1.0 (zantech.mengaji)'},
            )
            .timeout(const Duration(seconds: 10)); // Timeout per server

        if (response.statusCode == 200) {
          final data = json.decode(response.body);
          if (data == null || data['elements'] == null) {
            return [];
          }
          final elements = data['elements'] as List<dynamic>;

          return elements.map((e) {
            // Untuk 'way' (bangunan), koordinat ada di 'center'
            final lat = e['lat'] ?? e['center']['lat'];
            final lon = e['lon'] ?? e['center']['lon'];

            return Mosque.fromJson({
              ...(e as Map<String, dynamic>),
              'lat': lat,
              'lon': lon,
            });
          }).toList();
        } else {
          // Jika 429 (Too Many Requests) atau 504 (Gateway Timeout), lanjut ke server berikutnya
          if (response.statusCode == 429 || response.statusCode >= 500) {
            // print('Server $baseUrl busy/error: ${response.statusCode}. Trying next...');
            continue;
          }
          throw Exception('Gagal memuat data masjid: ${response.statusCode}');
        }
      } catch (e) {
        lastException = Exception(e);
        final msg = e.toString();
        // Hanya lanjut jika timeout atau socket/connection error
        if (msg.contains('Timeout') ||
            msg.contains('Socket') ||
            msg.contains('Client') ||
            msg.contains('504')) {
          // print('Connection error to $baseUrl: $msg. Trying next...');
          continue;
        }
        break; // Error lain (misal parsing), berhenti mencoba
      }
    }

    // Jika semua server gagal
    final msg = lastException?.toString() ?? 'Gagal menghubungi server.';
    if (msg.contains('504')) {
      throw Exception(
        'Semua server sibuk (504). Silakan coba beberapa saat lagi.',
      );
    }
    if (msg.contains('SocketException') || msg.contains('ClientException')) {
      throw Exception('Koneksi internet bermasalah. Periksa jaringan Anda.');
    }
    if (msg.contains('TimeoutException')) {
      throw Exception(
        'Koneksi timeout. Silakan periksa jaringan dan coba lagi.',
      );
    }
    throw Exception(msg.replaceAll('Exception: ', ''));
  }

  Future<List<LatLng>> getRoute(LatLng start, LatLng end) async {
    // OSRM Public Server
    final url = Uri.parse(
      'https://router.project-osrm.org/route/v1/driving/'
      '${start.longitude},${start.latitude};'
      '${end.longitude},${end.latitude}'
      '?overview=full&geometries=geojson',
    );

    try {
      final response = await _client.get(url);
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final routes = data['routes'] as List<dynamic>;
        if (routes.isNotEmpty) {
          final geometry = routes[0]['geometry'];
          final coordinates = geometry['coordinates'] as List<dynamic>;

          return coordinates.map((coord) {
            final lat = (coord[1] as num).toDouble();
            final lng = (coord[0] as num).toDouble();
            return LatLng(lat, lng);
          }).toList();
        }
      }
      return [];
    } catch (e) {
      throw Exception('Gagal memuat rute: $e');
    }
  }
}
