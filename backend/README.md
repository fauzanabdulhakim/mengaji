# Mengaji Gateway Backend (Optional Self-Hosted Service)

A lightweight, zero-framework Node.js API gateway, caching proxy, and OTA Al-Qur'an dataset server designed to accelerate the **Mengaji** Flutter app.

> **Note:** The mobile application works even without this backend by automatically falling back to public upstream APIs. Self-hosting this gateway improves latency, reduces upstream rate-limit pressure via disk caching, and serves the ~1 MB offline Qur'an dataset ZIP.

---

## Features

- **OTA Al-Qur'an Dataset Builder:** Automatically fetches, bundles, and serves all 114 Surahs (Uthmani text, Indonesian translation, Tajweed metadata) as a SHA-256-verified ZIP archive.
- **Prayer Time Caching Proxy:** Disk-cached proxy for Indonesian city/regency schedules (MyQuran API v2) with strict numeric city ID and date validation.
- **Geohash Mosque & Route Proxy:** Caches Overpass API nearby mosque queries by Geohash and proxies OSRM routing with coordinate and radius validation.
- **Built-in Abuse Protection:** Per-IP in-memory rate limiting (`429 Too Many Requests` + `Retry-After`), configurable CORS origin, and sanitized error responses.

---

## Quick Start

### Run with Node.js (Node 18+)

```bash
cd backend
npm install
PORT=8095 PUBLIC_BASE_URL=http://localhost:8095 DATA_DIR=./data npm start
```

### Run with Docker Compose

```bash
cd backend
PUBLIC_BASE_URL=https://api.yourdomain.com ALLOWED_ORIGIN=https://yourdomain.com docker compose up -d --build
```

Point the Flutter app to your self-hosted gateway without modifying source code:

```bash
flutter run --dart-define=API_BASE_URL=https://api.yourdomain.com
```

---

## Environment Variables

| Variable | Default | Description |
| --- | --- | --- |
| `PORT` | `8095` | HTTP listening port inside the container/process. |
| `PUBLIC_BASE_URL` | `https://mengaji.zhntopup.com` | Public base URL used for manifest download links and canonical metadata. |
| `DATA_DIR` | `/data` | Directory for OTA dataset archives and JSON disk caches. |
| `AUTO_BUILD_DATASET` | `true` | Automatically builds the OTA Qur'an ZIP on startup if missing. |
| `ALLOWED_ORIGIN` | `*` | Value for `Access-Control-Allow-Origin`. Restrict to your domain in production. |
| `RATE_LIMIT_WINDOW_MS` | `60000` | Sliding window duration (ms) for per-IP rate limiting. |
| `RATE_LIMIT_MAX` | `120` | Maximum requests per IP per window. |

---

## API Endpoints

| Method | Endpoint | Description |
| --- | --- | --- |
| `GET` | `/api/v1/health` | Service health status and cache/dataset runtime statistics. |
| `GET` | `/datasets/manifest.json` | Latest OTA Al-Qur'an dataset version, size, and SHA-256 checksum. |
| `GET` | `/datasets/quran_v4_id.zip` | Downloadable offline 30-Juz Al-Qur'an archive. |
| `GET` | `/api/v1/quran/surahs` | Cached list of all 114 Surahs. |
| `GET` | `/api/v1/quran/surahs/:id` | Cached Surah verses, translation, and Tajweed data (`1–114`). |
| `GET` | `/api/v1/sholat/kota/semua` | Cached list of Indonesian cities and regencies. |
| `GET` | `/api/v1/sholat/jadwal/:cityId/:year/:month/:day` | Daily prayer schedule (numeric `cityId`, valid calendar date). |
| `GET` | `/api/v1/sholat/jadwal/:cityId/:year/:month` | Monthly prayer schedule. |
| `GET` | `/api/v1/mosques?lat=&lng=&radius=` | Geohash-cached nearby mosques (`radius` clamped to `100–15000` meters). |
| `GET` | `/api/v1/mosques/route?startLat=&startLng=&endLat=&endLng=` | OSRM driving/walking route GeoJSON between two coordinates. |
| `GET` | `/api/v1/topics` | Curated Smart Search ("Temukan Jawaban") topics. |

---

## Production Hardening Recommendations

When deploying publicly, always run this container behind a reverse proxy (Caddy, Nginx, or Cloudflare) with:
- TLS/HTTPS termination
- Upstream/edge rate limiting & WAF rules
- Strict `ALLOWED_ORIGIN` configuration
- Disk usage monitoring on the `/data` volume
