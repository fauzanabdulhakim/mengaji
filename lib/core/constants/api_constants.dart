// Konstanta endpoint API Gateway & OTA Dataset Server di VPS (zhntopup.com/mengaji)
// Dilengkapi dengan URL fallback ke API publik apabila VPS sedang tidak terjangkau.

/// Base URL utama untuk layanan Mengaji (dapat dioverride lewat `--dart-define=API_BASE_URL=...`)
const String kVpsGatewayBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'https://mengaji.zhntopup.com',
);

/// Endpoint manifest OTA Dataset Al-Qur'an v4 (ZIP 30 Juz, Terjemahan & Tajwid)
const String kVpsDatasetManifestUrl = '$kVpsGatewayBaseUrl/datasets/manifest.json';

/// Endpoint Proxy & Cache Al-Qur'an di VPS (kompatibel dengan Quran.com API v4)
const String kVpsQuranApiBaseUrl = '$kVpsGatewayBaseUrl/api/v1/quran';
const String kPublicQuranApiBaseUrl = 'https://api.quran.com/api/v4';

/// Endpoint Proxy & Cache Jadwal Sholat di VPS (kompatibel dengan MyQuran API v2)
const String kVpsSholatApiBaseUrl = '$kVpsGatewayBaseUrl/api/v1/sholat';
const String kPublicSholatApiBaseUrl = 'https://api.myquran.com/v2/sholat';

/// Endpoint Geohash Proxy Pencarian Masjid Terdekat & Rute OSRM di VPS
const String kVpsMosquesApiUrl = '$kVpsGatewayBaseUrl/api/v1/mosques';
const String kVpsMosquesRouteApiUrl = '$kVpsGatewayBaseUrl/api/v1/mosques/route';

/// Endpoint Topik Kurasi Dinamis ("Temukan Jawaban" / Smart Search) di VPS
const String kVpsTopicsApiUrl = '$kVpsGatewayBaseUrl/api/v1/topics';
