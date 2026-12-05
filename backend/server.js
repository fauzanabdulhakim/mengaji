/**
 * Mengaji API Gateway, Geohash Caching Proxy & OTA Dataset Server
 * Berjalan di dalam Docker container (mengaji-api) di belakang Caddy (zhntopup.com/mengaji)
 */

const http = require('node:http');
const crypto = require('node:crypto');
const fs = require('node:fs');
const fsp = require('node:fs/promises');
const path = require('node:path');
const AdmZip = require('adm-zip');

const PORT = parseInt(process.env.PORT || '8095', 10);
const PUBLIC_BASE_URL = (process.env.PUBLIC_BASE_URL || 'https://mengaji.zhntopup.com').replace(/\/$/, '');
const DATA_DIR = process.env.DATA_DIR || '/data';
const AUTO_BUILD_DATASET = (process.env.AUTO_BUILD_DATASET || 'true') === 'true';
const ALLOWED_ORIGIN = process.env.ALLOWED_ORIGIN || '*';
const RATE_LIMIT_WINDOW_MS = parseInt(process.env.RATE_LIMIT_WINDOW_MS || '60000', 10);
const RATE_LIMIT_MAX = parseInt(process.env.RATE_LIMIT_MAX || '120', 10);

// Rate limiter per IP sederhana untuk mencegah penyalahgunaan proxy
const rateLimitStore = new Map();
function isRateLimited(req) {
  const forwarded = req.headers['x-forwarded-for'];
  const clientIp = (typeof forwarded === 'string' ? forwarded.split(',')[0].trim() : '') || req.socket.remoteAddress || 'unknown';
  const now = Date.now();
  const entry = rateLimitStore.get(clientIp);
  if (!entry || now > entry.resetAt) {
    rateLimitStore.set(clientIp, { count: 1, resetAt: now + RATE_LIMIT_WINDOW_MS });
    return false;
  }
  entry.count += 1;
  return entry.count > RATE_LIMIT_MAX;
}
setInterval(() => {
  const now = Date.now();
  for (const [ip, entry] of rateLimitStore.entries()) {
    if (now > entry.resetAt) rateLimitStore.delete(ip);
  }
}, RATE_LIMIT_WINDOW_MS).unref();

function isValidLatLng(lat, lng) {
  return !Number.isNaN(lat) && !Number.isNaN(lng) && lat >= -90 && lat <= 90 && lng >= -180 && lng <= 180;
}

const DIRS = {
  datasets: path.join(DATA_DIR, 'datasets'),
  rawDataset: path.join(DATA_DIR, 'datasets', 'raw_v4'),
  quranCache: path.join(DATA_DIR, 'cache', 'quran'),
  sholatCache: path.join(DATA_DIR, 'cache', 'sholat'),
  mosqueCache: path.join(DATA_DIR, 'cache', 'mosques'),
};

// Statistik runtime untuk pemantauan kesehatan layanan
const stats = {
  startedAt: new Date().toISOString(),
  requestsTotal: 0,
  cacheHits: 0,
  cacheMisses: 0,
  datasetStatus: 'initializing',
  datasetProgress: '0/114',
  datasetVersion: '4.0.0',
  datasetSha256: null,
  datasetSizeBytes: 0,
};

// Pastikan seluruh direktori penyimpanan tersedia
for (const dir of Object.values(DIRS)) {
  fs.mkdirSync(dir, { recursive: true });
}

// Topik kurasi default untuk fitur "Temukan Jawaban" (Smart Search)
const DEFAULT_TOPICS = [
  {
    id: 'sedih',
    title: 'Sedih & Duka',
    emoji: '😢',
    keywords: ['sedih', 'duka', 'menangis', 'kecewa', 'patah hati', 'kehilangan', 'berduka', 'pilu', 'galau'],
    references: [
      { surahNumber: 9, ayahNumber: 40, note: 'Jangan bersedih, sesungguhnya Allah bersama kita' },
      { surahNumber: 94, ayahNumber: 5, note: 'Bersama kesulitan ada kemudahan' },
      { surahNumber: 94, ayahNumber: 6, note: 'Janji kemudahan yang diulang dua kali' },
      { surahNumber: 2, ayahNumber: 286, note: 'Allah tidak membebani seseorang melainkan sesuai kesanggupannya' },
      { surahNumber: 12, ayahNumber: 86, note: 'Mengadukan kesedihan hanya kepada Allah' },
      { surahNumber: 3, ayahNumber: 139, note: 'Janganlah kamu bersikap lemah dan janganlah bersedih hati' },
    ],
  },
  {
    id: 'cemas',
    title: 'Cemas & Takut',
    emoji: '😰',
    keywords: ['cemas', 'takut', 'gelisah', 'khawatir', 'panik', 'was-was', 'overthinking', 'ragu', 'bingung', 'stres', 'stress', 'tegang'],
    references: [
      { surahNumber: 13, ayahNumber: 28, note: 'Hanya dengan mengingat Allah hati menjadi tenteram' },
      { surahNumber: 2, ayahNumber: 112, note: 'Tidak ada rasa takut dan tidak bersedih hati bagi orang yang berserah diri' },
      { surahNumber: 65, ayahNumber: 3, note: 'Barangsiapa bertawakal kepada Allah, niscaya Allah akan mencukupkan keperluannya' },
      { surahNumber: 20, ayahNumber: 46, note: 'Jangan takut, sesungguhnya Aku bersama kamu' },
      { surahNumber: 3, ayahNumber: 173, note: 'Cukuplah Allah menjadi Penolong kami' },
    ],
  },
  {
    id: 'putus_asa',
    title: 'Putus Asa & Lelah',
    emoji: '😔',
    keywords: ['putus asa', 'menyerah', 'lelah', 'capek', 'hampa', 'gagal', 'tidak berguna', 'bunuh diri', 'mati', 'berat', 'beban'],
    references: [
      { surahNumber: 39, ayahNumber: 53, note: 'Janganlah berputus asa dari rahmat Allah' },
      { surahNumber: 12, ayahNumber: 87, note: 'Jangan berputus asa dari rahmat Allah' },
      { surahNumber: 93, ayahNumber: 3, note: 'Tuhanmu tidak meninggalkanmu dan tidak pula membencimu' },
      { surahNumber: 93, ayahNumber: 4, note: 'Kehidupan akhirat lebih baik bagimu dari permulaan' },
      { surahNumber: 29, ayahNumber: 69, note: 'Allah beserta orang-orang yang berbuat baik' },
    ],
  },
  {
    id: 'marah',
    title: 'Marah & Kesal',
    emoji: '😠',
    keywords: ['marah', 'kesal', 'emosi', 'benci', 'dendam', 'jengkel', 'sakit hati', 'dizalimi', 'fitnah', 'jahat'],
    references: [
      { surahNumber: 3, ayahNumber: 134, note: 'Orang-orang yang menahan amarahnya dan memaafkan kesalahan orang lain' },
      { surahNumber: 41, ayahNumber: 34, note: 'Tolaklah kejahatan dengan cara yang lebih baik' },
      { surahNumber: 42, ayahNumber: 40, note: 'Barangsiapa memaafkan dan berbuat baik, pahalanya atas tanggungan Allah' },
      { surahNumber: 7, ayahNumber: 199, note: 'Jadilah pemaaf dan suruhlah orang mengerjakan yang makruf' },
    ],
  },
  {
    id: 'kesepian',
    title: 'Kesepian & Sendiri',
    emoji: '🥺',
    keywords: ['kesepian', 'sendiri', 'sepi', 'terasing', 'dijauhi', 'ditinggalkan', 'tidak punya teman'],
    references: [
      { surahNumber: 50, ayahNumber: 16, note: 'Kami lebih dekat kepadanya daripada urat lehernya' },
      { surahNumber: 2, ayahNumber: 186, note: 'Sesungguhnya Aku adalah dekat, Aku mengabulkan permohonan orang yang berdoa' },
      { surahNumber: 57, ayahNumber: 4, note: 'Dia bersama kamu di mana saja kamu berada' },
    ],
  },
  {
    id: 'syukur',
    title: 'Bahagia & Syukur',
    emoji: '🤲',
    keywords: ['bahagia', 'senang', 'syukur', 'bersyukur', 'beruntung', 'nikmat', 'sukses', 'berhasil', 'gembira', 'tenang', 'damai'],
    references: [
      { surahNumber: 14, ayahNumber: 7, note: 'Jika kamu bersyukur, pasti Kami akan menambah nikmat kepadamu' },
      { surahNumber: 55, ayahNumber: 13, note: 'Maka nikmat Tuhan kamu yang manakah yang kamu dustakan?' },
      { surahNumber: 16, ayahNumber: 18, note: 'Jika kamu menghitung nikmat Allah, niscaya kamu tidak dapat menentukan jumlahnya' },
      { surahNumber: 93, ayahNumber: 11, note: 'Dan terhadap nikmat Tuhanmu, maka hendaklah kamu siarkan' },
    ],
  },
  {
    id: 'rezeki',
    title: 'Rezeki & Finansial',
    emoji: '🌾',
    keywords: ['rezeki', 'uang', 'hutang', 'miskin', 'kerja', 'usaha', 'bisnis', 'sulit ekonomi', 'nafkah', 'sempit'],
    references: [
      { surahNumber: 65, ayahNumber: 2, note: 'Barangsiapa bertakwa kepada Allah niscaya Dia akan mengadakan baginya jalan keluar' },
      { surahNumber: 65, ayahNumber: 3, note: 'Dan memberinya rezeki dari arah yang tiada disangka-sangkanya' },
      { surahNumber: 11, ayahNumber: 6, note: 'Tidak ada suatu binatang melata pun di bumi melainkan Allah-lah yang memberi rezekinya' },
      { surahNumber: 51, ayahNumber: 58, note: 'Sesungguhnya Allah Dialah Maha Pemberi rezeki Yang mempunyai Kekuatan lagi Sangat Kokoh' },
    ],
  },
  {
    id: 'taubat',
    title: 'Taubat & Ampunan',
    emoji: '💧',
    keywords: ['dosa', 'taubat', 'tobat', 'maksiat', 'ampunan', 'menyesal', 'bersalah', 'kotor', 'khilaf'],
    references: [
      { surahNumber: 39, ayahNumber: 53, note: 'Sesungguhnya Allah mengampuni dosa-dosa semuanya' },
      { surahNumber: 4, ayahNumber: 110, note: 'Barangsiapa berbuat kejahatan lalu memohon ampun kepada Allah, niscaya ia mendapati Allah Maha Pengampun' },
      { surahNumber: 25, ayahNumber: 70, note: 'Kecuali orang-orang yang bertaubat, beriman dan mengerjakan amal saleh; kejahatan mereka diganti Allah dengan kebajikan' },
      { surahNumber: 66, ayahNumber: 8, note: 'Bertaubatlah kepada Allah dengan taubatan nasuhaa (taubat yang semurni-murninya)' },
    ],
  },
  {
    id: 'keluarga',
    title: 'Keluarga & Jodoh',
    emoji: '🏡',
    keywords: ['keluarga', 'jodoh', 'pasangan', 'suami', 'istri', 'anak', 'orang tua', 'ibu', 'ayah', 'menikah', 'rumah tangga'],
    references: [
      { surahNumber: 30, ayahNumber: 21, note: 'Dia menciptakan pasangan-pasangan untukmu agar kamu cenderung dan merasa tenteram kepadanya' },
      { surahNumber: 25, ayahNumber: 74, note: 'Anugerahkanlah kepada kami pasangan dan keturunan kami sebagai penyenang hati' },
      { surahNumber: 17, ayahNumber: 23, note: 'Hendaklah kamu berbuat baik pada ibu bapakmu dengan sebaik-baiknya' },
      { surahNumber: 17, ayahNumber: 24, note: 'Wahai Tuhanku, kasihilah mereka keduanya, sebagaimana mereka berdua telah mendidik aku waktu kecil' },
    ],
  },
  {
    id: 'sabar',
    title: 'Sabar & Ujian',
    emoji: '🛡️',
    keywords: ['sabar', 'ujian', 'cobaan', 'musibah', 'sakit', 'penyakit', 'sembuh', 'tabah', 'ikhlas'],
    references: [
      { surahNumber: 2, ayahNumber: 153, note: 'Jadikanlah sabar dan sholat sebagai penolongmu; sesungguhnya Allah beserta orang-orang yang sabar' },
      { surahNumber: 2, ayahNumber: 155, note: 'Dan berikanlah berita gembira kepada orang-orang yang sabar' },
      { surahNumber: 26, ayahNumber: 80, note: 'Dan apabila aku sakit, Dialah Yang menyembuhkan aku' },
      { surahNumber: 39, ayahNumber: 10, note: 'Sesungguhnya hanya orang-orang yang bersabarlah yang dicukupkan pahala mereka tanpa batas' },
    ],
  },
];

const TOPICS_FILE = path.join(DATA_DIR, 'topics.json');
if (!fs.existsSync(TOPICS_FILE)) {
  fs.writeFileSync(TOPICS_FILE, JSON.stringify(DEFAULT_TOPICS, null, 2), 'utf8');
}

/**
 * Helper pembaca dan penulis cache JSON berbasis file dengan TTL
 */
async function readCacheFile(filePath, ttlMs) {
  try {
    const stat = await fsp.stat(filePath);
    const age = Date.now() - stat.mtimeMs;
    const raw = await fsp.readFile(filePath, 'utf8');
    const data = JSON.parse(raw);
    return { data, isExpired: ttlMs > 0 && age > ttlMs };
  } catch (_) {
    return null;
  }
}

async function writeCacheFile(filePath, data) {
  try {
    const tmpPath = `${filePath}.tmp.${process.pid}`;
    await fsp.writeFile(tmpPath, JSON.stringify(data), 'utf8');
    await fsp.rename(tmpPath, filePath);
  } catch (err) {
    console.error(`[Cache] Gagal menulis cache ${filePath}:`, err.message);
  }
}

/**
 * Helper HTTP Fetch dengan timeout
 */
async function fetchWithTimeout(url, options = {}, timeoutMs = 15000) {
  const controller = new AbortController();
  const id = setTimeout(() => controller.abort(), timeoutMs);
  try {
    const res = await fetch(url, {
      ...options,
      signal: controller.signal,
      headers: {
        'User-Agent': 'MengajiApp/1.0 (zantech.mengaji)',
        Accept: 'application/json',
        ...(options.headers || {}),
      },
    });
    return res;
  } finally {
    clearTimeout(id);
  }
}

/**
 * Menghapus tag HTML pada teks terjemahan (identik dengan QuranRemoteDataSource._stripHtml)
 */
function stripHtml(text) {
  if (!text) return '';
  if (!text.includes('<')) return text;
  return text.replace(/<[^>]*>/gi, '');
}

/**
 * Memetakan class CSS tajwid ke tipe TajweedType pada aplikasi Mengaji
 */
function mapTajweedCssToType(cssClass) {
  const v = (cssClass || '').trim().toLowerCase();
  if (!v) return null;
  if (v.includes('ikhafa')) return 'ikhfa';
  if (v.includes('idgham')) return 'idgham';
  if (v.includes('iqlab')) return 'iqlab';
  if (v.includes('ghunnah')) return 'ghunnah';
  if (v.includes('qalq')) return 'qalqalah';
  if (v.includes('madda_normal')) return 'mad';
  if (v.includes('madda_obligatory')) return 'madWajib';
  if (v.includes('madda_permissible')) return 'madJaiz';
  if (v.includes('madda_necessary')) return 'madLazim';
  return null;
}

function tajweedExplanation(type) {
  const map = {
    ikhfa: 'Ikhfa',
    idgham: 'Idgham',
    iqlab: 'Iqlab',
    ghunnah: 'Ghunnah',
    qalqalah: 'Qalqalah',
    mad: 'Mad',
    madWajib: 'Mad wajib',
    madJaiz: 'Mad jaiz',
    madLazim: 'Mad lazim',
  };
  return map[type] || 'Tajwid';
}

/**
 * Mem-parse HTML tajwid dari Quran.com v4 menjadi array mark indeks karakter
 * (identik dengan QuranRemoteDataSource._parseTajweedFromHtml)
 */
function parseTajweedFromHtml(html) {
  if (!html) return [];
  const marks = [];
  let bufferLen = 0;
  let currentType = null;
  let currentStart = null;
  let i = 0;

  while (i < html.length) {
    const ch = html[i];
    if (ch === '<') {
      const close = html.indexOf('>', i + 1);
      if (close === -1) break;
      const tag = html.substring(i + 1, close).trim();
      const isClosing = tag.startsWith('/');
      const rawName = isClosing ? tag.substring(1) : tag;
      const tagName = rawName.split(/\s+/)[0];
      if (tagName === 'span') {
        const endSpan = html.indexOf('</span>', close + 1);
        i = endSpan === -1 ? close + 1 : endSpan + '</span>'.length;
        continue;
      }
      if (tagName !== 'tajweed') {
        i = close + 1;
        continue;
      }
      if (!isClosing) {
        let css = '';
        const classMatch = tag.match(/class=["']?([^"'\s>]+)["']?/i);
        if (classMatch) css = classMatch[1];
        currentType = mapTajweedCssToType(css);
        currentStart = bufferLen;
      } else {
        if (currentType !== null && currentStart !== null && bufferLen > currentStart) {
          marks.push({
            start_index: currentStart,
            end_index: bufferLen,
            type: currentType,
            explanation: tajweedExplanation(currentType),
          });
        }
        currentType = null;
        currentStart = null;
      }
      i = close + 1;
    } else {
      bufferLen++;
      i++;
    }
  }
  return marks;
}

/**
 * Mengambil & menyimpan cache daftar 114 surah dari Quran.com API v4
 */
async function getOrFetchChapters() {
  const cacheFile = path.join(DIRS.quranCache, 'chapters_id.json');
  const cached = await readCacheFile(cacheFile, 30 * 24 * 3600 * 1000);
  if (cached && !cached.isExpired) {
    stats.cacheHits++;
    return cached.data;
  }
  stats.cacheMisses++;
  const res = await fetchWithTimeout('https://api.quran.com/api/v4/chapters?language=id');
  if (!res.ok) {
    if (cached) return cached.data;
    throw new Error(`Quran.com chapters status ${res.status}`);
  }
  const data = await res.json();
  await writeCacheFile(cacheFile, data);
  return data;
}

/**
 * Mengambil & menyimpan cache ayat + terjemahan untuk 1 surah
 */
async function getOrFetchSurahVerses(surahNumber) {
  const cacheFile = path.join(DIRS.quranCache, `verses_${surahNumber}.json`);
  const cached = await readCacheFile(cacheFile, 30 * 24 * 3600 * 1000);
  if (cached && !cached.isExpired) {
    stats.cacheHits++;
    return cached.data;
  }
  stats.cacheMisses++;
  const url =
    `https://api.quran.com/api/v4/verses/by_chapter/${surahNumber}` +
    `?language=id&words=false&page=1&per_page=300` +
    `&fields=text_uthmani,juz_number,page_number,chapter_id&translations=33`;
  const res = await fetchWithTimeout(url);
  if (!res.ok) {
    if (cached) return cached.data;
    throw new Error(`Quran.com verses surah ${surahNumber} status ${res.status}`);
  }
  const data = await res.json();
  await writeCacheFile(cacheFile, data);
  return data;
}

/**
 * Mengambil & menyimpan cache markup tajwid untuk 1 surah
 */
async function getOrFetchSurahTajweed(surahNumber) {
  const cacheFile = path.join(DIRS.quranCache, `tajweed_${surahNumber}.json`);
  const cached = await readCacheFile(cacheFile, 30 * 24 * 3600 * 1000);
  if (cached && !cached.isExpired) {
    stats.cacheHits++;
    return cached.data;
  }
  stats.cacheMisses++;
  const url = `https://api.quran.com/api/v4/quran/verses/uthmani_tajweed?chapter_number=${surahNumber}`;
  const res = await fetchWithTimeout(url);
  if (!res.ok) {
    if (cached) return cached.data;
    throw new Error(`Quran.com tajweed surah ${surahNumber} status ${res.status}`);
  }
  const data = await res.json();
  await writeCacheFile(cacheFile, data);
  return data;
}

/**
 * Builder Otomatis Paket OTA Dataset (quran_v4_id.zip + manifest.json)
 * Kompatibel 100% dengan DataImporter & DatasetInstaller di aplikasi Flutter Mengaji
 */
let isBuildingDataset = false;
async function ensureOtaDatasetPackage() {
  if (isBuildingDataset) return;
  const zipPath = path.join(DIRS.datasets, 'quran_v4_id.zip');
  const manifestPath = path.join(DIRS.datasets, 'manifest.json');

  if (fs.existsSync(zipPath) && fs.existsSync(manifestPath)) {
    try {
      const buf = await fsp.readFile(zipPath);
      const hash = crypto.createHash('sha256').update(buf).digest('hex');
      stats.datasetSha256 = hash;
      stats.datasetSizeBytes = buf.length;
      stats.datasetStatus = 'ready';
      stats.datasetProgress = '114/114';

      // Perbarui URL di manifest jika PUBLIC_BASE_URL berubah
      const manifest = {
        version: stats.datasetVersion,
        packages: [
          {
            id: 'quran_v4_id',
            label: 'Al-Qur\'an Lengkap 30 Juz, Terjemahan Indonesia & Tajwid',
            size_bytes: buf.length,
            sha256: hash,
            url: `${PUBLIC_BASE_URL}/datasets/quran_v4_id.zip`,
          },
        ],
      };
      await fsp.writeFile(manifestPath, JSON.stringify(manifest, null, 2), 'utf8');
      console.log(`[Dataset] Paket OTA quran_v4_id.zip siap (${(buf.length / 1024 / 1024).toFixed(2)} MB, sha256=${hash.slice(0, 12)}...)`);
      return;
    } catch (err) {
      console.warn('[Dataset] Gagal memuat paket yang ada, membuat ulang:', err.message);
    }
  }

  isBuildingDataset = true;
  stats.datasetStatus = 'building';
  console.log('[Dataset] Memulai pembangunan paket OTA quran_v4_id.zip (114 Surah)...');

  try {
    const chaptersData = await getOrFetchChapters();
    const chapters = chaptersData.chapters || [];
    const surahsJson = chapters.map((c) => ({
      number: c.id,
      name_arabic: c.name_arabic,
      name_transliteration: c.name_simple,
      name_translation: stripHtml((c.translated_name && c.translated_name.name) || c.name_simple),
      number_of_ayahs: c.verses_count,
      revelation_type: (c.revelation_place || '').toLowerCase() === 'makkah' ? 'Meccan' : 'Medinan',
    }));

    const zip = new AdmZip();
    zip.addFile('surahs.json', Buffer.from(JSON.stringify(surahsJson), 'utf8'));

    const allTranslationsId = [];

    // Unduh 114 surah dalam batch 6 surah paralel agar cepat dan ramah rate-limit
    const batchSize = 6;
    for (let start = 1; start <= 114; start += batchSize) {
      const end = Math.min(114, start + batchSize - 1);
      const nums = [];
      for (let n = start; n <= end; n++) nums.push(n);

      await Promise.all(
        nums.map(async (surahNum) => {
          const [versesData, tajweedData] = await Promise.all([
            getOrFetchSurahVerses(surahNum),
            getOrFetchSurahTajweed(surahNum),
          ]);

          const tajweedByKey = {};
          for (const tv of tajweedData.verses || []) {
            if (tv && tv.verse_key && tv.text_uthmani_tajweed) {
              tajweedByKey[tv.verse_key] = tv.text_uthmani_tajweed;
            }
          }

          const ayahsList = [];
          const tajweedList = [];

          for (const v of versesData.verses || []) {
            const verseNumber = v.verse_number;
            const ayahId = surahNum * 1000 + verseNumber;
            const textUthmani = v.text_uthmani || '';
            const juzNumber = Math.max(0, (v.juz_number || 1) - 1);
            const pageNumber = v.page_number || 1;

            ayahsList.push({
              id: ayahId,
              number: verseNumber,
              surah_number: surahNum,
              text_arabic: textUthmani,
              text_uthmani: textUthmani,
              juz_number: juzNumber,
              page_number: pageNumber,
            });

            const translations = v.translations || [];
            if (translations.length > 0 && translations[0].text) {
              allTranslationsId.push({
                ayah_id: ayahId,
                text: stripHtml(translations[0].text),
              });
            }

            const html = v.verse_key ? tajweedByKey[v.verse_key] : null;
            if (html) {
              const marks = parseTajweedFromHtml(html);
              for (const m of marks) {
                tajweedList.push({
                  ayah_id: ayahId,
                  ...m,
                });
              }
            }
          }

          const padded = String(surahNum).padStart(3, '0');
          zip.addFile(`ayahs_${padded}.json`, Buffer.from(JSON.stringify(ayahsList), 'utf8'));
          zip.addFile(`tajweed_${padded}.json`, Buffer.from(JSON.stringify(tajweedList), 'utf8'));
        })
      );

      stats.datasetProgress = `${end}/114`;
    }

    // Urutkan terjemahan berdasarkan ayah_id
    allTranslationsId.sort((a, b) => a.ayah_id - b.ayah_id);
    zip.addFile('translations_id.json', Buffer.from(JSON.stringify(allTranslationsId), 'utf8'));

    const zipBuffer = zip.toBuffer();
    const hash = crypto.createHash('sha256').update(zipBuffer).digest('hex');

    await fsp.writeFile(zipPath, zipBuffer);

    const manifest = {
      version: stats.datasetVersion,
      packages: [
        {
          id: 'quran_v4_id',
          label: 'Al-Qur\'an Lengkap 30 Juz, Terjemahan Indonesia & Tajwid',
          size_bytes: zipBuffer.length,
          sha256: hash,
          url: `${PUBLIC_BASE_URL}/datasets/quran_v4_id.zip`,
        },
      ],
    };
    await fsp.writeFile(manifestPath, JSON.stringify(manifest, null, 2), 'utf8');

    stats.datasetSha256 = hash;
    stats.datasetSizeBytes = zipBuffer.length;
    stats.datasetStatus = 'ready';
    console.log(`[Dataset] Selesai membangun quran_v4_id.zip (${(zipBuffer.length / 1024 / 1024).toFixed(2)} MB, sha256=${hash})`);
  } catch (err) {
    stats.datasetStatus = `error: ${err.message}`;
    console.error('[Dataset] Gagal membangun paket OTA:', err);
  } finally {
    isBuildingDataset = false;
  }
}

/**
 * Proxy & Cache Pencarian Masjid Terdekat berbasis Geohash Grid (~550m)
 * Mengombinasikan Overpass API dan Photon OpenStreetMap Spatial Search agar bebas error 504
 */
const OVERPASS_MIRRORS = [
  'https://overpass-api.de/api/interpreter',
  'https://maps.mail.ru/osm/tools/overpass/api/interpreter',
];

async function fetchMosquesFromPhoton(lat, lng, radiusMeters) {
  // Hitung bounding box di sekitar koordinat pengguna (perluas sedikit agar cakupan optimal)
  const effectiveRadius = Math.max(radiusMeters, 3000) * 1.5;
  const deltaLat = effectiveRadius / 111320.0;
  const deltaLng = effectiveRadius / (111320.0 * Math.cos((lat * Math.PI) / 180.0));
  const west = (lng - deltaLng).toFixed(4);
  const south = (lat - deltaLat).toFixed(4);
  const east = (lng + deltaLng).toFixed(4);
  const north = (lat + deltaLat).toFixed(4);
  const bbox = `${west},${south},${east},${north}`;

  const urls = [
    `https://photon.komoot.io/api/?q=Masjid&lat=${lat}&lon=${lng}&bbox=${bbox}&limit=35`,
    `https://photon.komoot.io/api/?q=Musholla&lat=${lat}&lon=${lng}&bbox=${bbox}&limit=15`,
  ];

  const responses = await Promise.allSettled(urls.map((u) => fetchWithTimeout(u, {}, 6000)));
  const seenIds = new Set();
  const elements = [];

  for (const r of responses) {
    if (r.status !== 'fulfilled' || !r.value.ok) continue;
    const geo = await r.value.json();
    for (const f of geo.features || []) {
      if (!f || !f.geometry || !Array.isArray(f.geometry.coordinates)) continue;
      const props = f.properties || {};
      const osmId = props.osm_id || Math.floor(Math.random() * 1e9);
      if (seenIds.has(osmId)) continue;
      seenIds.add(osmId);

      const [fLon, fLat] = f.geometry.coordinates;
      elements.push({
        type: 'node',
        id: osmId,
        lat: fLat,
        lon: fLon,
        tags: {
          name: props.name || 'Masjid',
          amenity: 'place_of_worship',
          religion: 'muslim',
          ...(props.street ? { 'addr:street': props.street } : {}),
          ...(props.district ? { 'addr:suburb': props.district } : {}),
          ...(props.city ? { 'addr:city': props.city } : {}),
          ...(props.postcode ? { 'addr:postcode': props.postcode } : {}),
        },
      });
    }
  }

  return { elements };
}

async function getNearbyMosquesCached(lat, lng, radius) {
  // Bulatkan koordinat ke grid ~550m
  const gridLat = (Math.round(lat * 200) / 200).toFixed(3);
  const gridLng = (Math.round(lng * 200) / 200).toFixed(3);
  const clampedRadius = Math.min(Math.max(parseInt(radius || '3000', 10), 500), 10000);
  const cacheKey = `mosques_${gridLat}_${gridLng}_${clampedRadius}.json`;
  const cacheFile = path.join(DIRS.mosqueCache, cacheKey);

  // Cache berlaku 30 hari di VPS
  const cached = await readCacheFile(cacheFile, 30 * 24 * 3600 * 1000);
  if (cached && !cached.isExpired && Array.isArray(cached.data?.elements) && cached.data.elements.length > 0) {
    stats.cacheHits++;
    return { data: cached.data, source: 'vps-cache' };
  }

  stats.cacheMisses++;

  // 1. Coba Photon OpenStreetMap Spatial Search terlebih dahulu (respon < 0.8 detik, bebas 504)
  try {
    const photonData = await fetchMosquesFromPhoton(lat, lng, clampedRadius);
    if (photonData.elements && photonData.elements.length > 0) {
      await writeCacheFile(cacheFile, photonData);
      return { data: photonData, source: 'photon-osm' };
    }
  } catch (_) {}

  // 2. Fallback ke Overpass Mirrors jika Photon kosong
  const query = `[out:json][timeout:12];nwr["amenity"="place_of_worship"]["religion"="muslim"](around:${clampedRadius},${lat},${lng});out center;`;

  for (const baseUrl of OVERPASS_MIRRORS) {
    try {
      const url = `${baseUrl}?data=${encodeURIComponent(query)}`;
      const res = await fetchWithTimeout(url, {}, 10000);
      if (res.ok) {
        const data = await res.json();
        await writeCacheFile(cacheFile, data);
        return { data, source: baseUrl };
      }
    } catch (_) {
      // Lanjut ke mirror berikutnya
    }
  }

  // 3. Jika semua upstream sibuk, kembalikan stale cache bila ada
  if (cached && cached.data) {
    return { data: cached.data, source: 'vps-stale-cache' };
  }

  return { data: { elements: [] }, source: 'fallback-empty' };
}

/**
 * Helper pengirim respons JSON
 */
function sendJson(res, statusCode, payload, extraHeaders = {}) {
  const body = JSON.stringify(payload);
  res.writeHead(statusCode, {
    'Content-Type': 'application/json; charset=utf-8',
    'Access-Control-Allow-Origin': ALLOWED_ORIGIN,
    'Access-Control-Allow-Methods': 'GET, HEAD, OPTIONS',
    ...extraHeaders,
  });
  res.end(body);
}

/**
 * Helper pengirim respons HTML SSR untuk SEO & Social Preview (OpenGraph)
 */
function sendHtml(res, statusCode, html, extraHeaders = {}) {
  res.writeHead(statusCode, {
    'Content-Type': 'text/html; charset=utf-8',
    'Cache-Control': 'public, max-age=3600, s-maxage=86400',
    ...extraHeaders,
  });
  res.end(html);
}

function escapeHtml(str) {
  return String(str || '')
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&#39;');
}

const PLAY_STORE_URL = 'https://play.google.com/store/apps/details?id=com.zantech.mengaji';

/**
 * Template Layout HTML5 SSR Ramah SEO, Googlebot, WhatsApp OpenGraph & Google Play App Indexing
 */
function renderSeoLayout({
  title,
  description,
  canonicalPath,
  keywords,
  jsonLdList = [],
  bodyHtml,
  deepLinkPath = '/',
}) {
  const canonicalUrl = `${PUBLIC_BASE_URL}${canonicalPath === '/' ? '' : canonicalPath}`;
  const cleanDeepPath = deepLinkPath === '/' ? '' : deepLinkPath;
  const intentUrl = `intent://mengaji.zhntopup.com${cleanDeepPath}#Intent;scheme=https;package=com.zantech.mengaji;S.browser_fallback_url=${encodeURIComponent(PLAY_STORE_URL)};end`;

  const defaultAppSchema = {
    '@context': 'https://schema.org',
    '@type': 'MobileApplication',
    name: 'Mengaji: Al Quran, Adzan, Kiblat',
    operatingSystem: 'Android, iOS, Web',
    applicationCategory: 'LifestyleApplication',
    inLanguage: 'id-ID',
    installUrl: PLAY_STORE_URL,
    downloadUrl: PLAY_STORE_URL,
    url: PUBLIC_BASE_URL,
    description:
      'Aplikasi Mengaji: Al-Qur\'an 30 Juz offline lengkap dengan tajwid berwarna, murottal audio, jadwal sholat Kemenag, alarm adzan otomatis, kompas arah kiblat akurat, pencari masjid terdekat, kalender puasa Hijriyah, dan tasbih digital.',
    offers: {
      '@type': 'Offer',
      price: '0',
      priceCurrency: 'IDR',
    },
  };

  const schemas = [defaultAppSchema, ...jsonLdList];
  const jsonLdScripts = schemas
    .map((s) => `<script type="application/ld+json">${JSON.stringify(s)}</script>`)
    .join('\n  ');

  return `<!DOCTYPE html>
<html lang="id">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>${escapeHtml(title)}</title>
  <meta name="description" content="${escapeHtml(description)}">
  <meta name="keywords" content="${escapeHtml(keywords || 'mengaji, al quran digital, baca quran online, terjemahan bahasa indonesia, tajwid berwarna, jadwal sholat, alarm adzan, arah kiblat, tasbih digital, masjid terdekat')}">
  <meta name="robots" content="index, follow, max-image-preview:large, max-snippet:-1">
  <meta name="theme-color" content="#0D8A38">
  <meta name="google-play-app" content="app-id=com.zantech.mengaji">
  <link rel="canonical" href="${escapeHtml(canonicalUrl)}">
  <link rel="alternate" href="android-app://com.zantech.mengaji/https/mengaji.zhntopup.com${escapeHtml(cleanDeepPath)}">

  <!-- Open Graph / WhatsApp / Facebook -->
  <meta property="og:type" content="article">
  <meta property="og:site_name" content="Mengaji - Al-Qur'an, Jadwal Sholat & Kiblat">
  <meta property="og:locale" content="id_ID">
  <meta property="og:title" content="${escapeHtml(title)}">
  <meta property="og:description" content="${escapeHtml(description)}">
  <meta property="og:url" content="${escapeHtml(canonicalUrl)}">

  <!-- Twitter Card -->
  <meta name="twitter:card" content="summary_large_image">
  <meta name="twitter:title" content="${escapeHtml(title)}">
  <meta name="twitter:description" content="${escapeHtml(description)}">

  <!-- Google Fonts Scheherazade New untuk kaligrafi Uthmani -->
  <link rel="preconnect" href="https://fonts.googleapis.com">
  <link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
  <link href="https://fonts.googleapis.com/css2?family=Plus+Jakarta+Sans:wght@400;600;700&family=Scheherazade+New:wght@400;700&display=swap" rel="stylesheet">

  ${jsonLdScripts}

  <style>
    :root {
      --primary: #0D8A38;
      --primary-dark: #096628;
      --bg: #F6F8F6;
      --card: #FFFFFF;
      --text: #111C14;
      --muted: #4E6153;
      --border: #DCE5DE;
    }
    @media (prefers-color-scheme: dark) {
      :root {
        --primary: #26E759;
        --primary-dark: #1BB844;
        --bg: #102215;
        --card: #172E1E;
        --text: #EDF5EE;
        --muted: #A3B8A7;
        --border: #26452F;
      }
    }
    * { box-sizing: border-box; }
    body {
      margin: 0;
      font-family: 'Plus Jakarta Sans', -apple-system, BlinkMacSystemFont, sans-serif;
      background: var(--bg);
      color: var(--text);
      line-height: 1.6;
      padding-bottom: 88px;
    }
    a { color: var(--primary); text-decoration: none; }
    a:hover { text-decoration: underline; }
    header.navbar {
      background: var(--card);
      border-bottom: 1px solid var(--border);
      position: sticky;
      top: 0;
      z-index: 20;
      padding: 12px 16px;
    }
    .container { max-width: 860px; margin: 0 auto; padding: 0 16px; }
    .nav-inner { display: flex; align-items: center; justify-content: space-between; max-width: 860px; margin: 0 auto; }
    .brand { font-weight: 700; font-size: 1.2rem; color: var(--primary); display: flex; align-items: center; gap: 8px; }
    .btn {
      display: inline-flex;
      align-items: center;
      gap: 8px;
      background: var(--primary);
      color: #00210B;
      font-weight: 700;
      padding: 10px 18px;
      border-radius: 999px;
      text-decoration: none !important;
      font-size: 0.92rem;
    }
    @media (prefers-color-scheme: light) {
      .btn { color: #FFFFFF; }
    }
    .hero {
      background: var(--card);
      border: 1px solid var(--border);
      border-radius: 20px;
      padding: 24px;
      margin: 20px 0;
    }
    .arabic {
      font-family: 'Scheherazade New', serif;
      font-size: 2rem;
      line-height: 2.1;
      text-align: right;
      direction: rtl;
      margin: 12px 0;
    }
    .ayah-card {
      background: var(--card);
      border: 1px solid var(--border);
      border-radius: 16px;
      padding: 20px;
      margin-bottom: 14px;
    }
    .ayah-header {
      display: flex;
      justify-content: space-between;
      align-items: center;
      font-size: 0.88rem;
      color: var(--muted);
      border-bottom: 1px solid var(--border);
      padding-bottom: 8px;
      margin-bottom: 12px;
    }
    .badge {
      background: rgba(13, 138, 56, 0.14);
      color: var(--primary);
      padding: 4px 12px;
      border-radius: 999px;
      font-weight: 600;
      font-size: 0.82rem;
    }
    .grid {
      display: grid;
      grid-template-columns: repeat(auto-fill, minmax(240px, 1fr));
      gap: 12px;
      margin: 16px 0;
    }
    .surah-item {
      background: var(--card);
      border: 1px solid var(--border);
      border-radius: 14px;
      padding: 14px 16px;
      display: flex;
      justify-content: space-between;
      align-items: center;
    }
    .sticky-cta {
      position: fixed;
      bottom: 0;
      left: 0;
      right: 0;
      background: var(--card);
      border-top: 1px solid var(--border);
      padding: 12px 16px;
      z-index: 30;
      box-shadow: 0 -4px 16px rgba(0,0,0,0.08);
    }
    .sticky-inner {
      max-width: 860px;
      margin: 0 auto;
      display: flex;
      align-items: center;
      justify-content: space-between;
      gap: 12px;
    }
  </style>
</head>
<body>
  <header class="navbar">
    <div class="nav-inner">
      <a class="brand" href="${PUBLIC_BASE_URL}/portal">📖 Mengaji</a>
      <a class="btn" href="${escapeHtml(intentUrl)}">📲 Buka di Aplikasi</a>
    </div>
  </header>
  <main class="container">
    ${bodyHtml}
  </main>
  <div class="sticky-cta">
    <div class="sticky-inner">
      <div>
        <strong>Aplikasi Mengaji (100% Gratis & Tanpa Iklan)</strong>
        <div style="font-size:0.82rem;color:var(--muted);">Al-Qur'an 30 Juz Offline, Tajwid Berwarna, Alarm Adzan & Kompas Kiblat</div>
      </div>
      <a class="btn" href="${escapeHtml(PLAY_STORE_URL)}" rel="noopener">Download di Play Store</a>
    </div>
  </div>
</body>
</html>`;
}

/**
 * HTTP Server Utama
 */
const server = http.createServer(async (req, res) => {
  stats.requestsTotal++;

  if (req.method === 'OPTIONS') {
    res.writeHead(204, {
      'Access-Control-Allow-Origin': ALLOWED_ORIGIN,
      'Access-Control-Allow-Methods': 'GET, HEAD, OPTIONS',
      'Access-Control-Allow-Headers': 'Content-Type, Authorization',
    });
    return res.end();
  }

  if (isRateLimited(req)) {
    return sendJson(
      res,
      429,
      { error: 'Too many requests. Please try again later.' },
      { 'Retry-After': String(Math.ceil(RATE_LIMIT_WINDOW_MS / 1000)) }
    );
  }

  const parsedUrl = new URL(req.url || '/', `http://${req.headers.host || 'localhost'}`);
  // Normalisasi path baik dipanggil lewat /mengaji/... maupun langsung /...
  const pathname = parsedUrl.pathname.replace(/^\/mengaji(?=\/|$)/, '') || '/';

  try {
    // 1. Health & Status Endpoint (JSON)
    if (pathname === '/api/v1/health') {
      return sendJson(res, 200, {
        status: 'ok',
        service: 'mengaji-vps-gateway',
        publicBaseUrl: PUBLIC_BASE_URL,
        stats,
      });
    }

    // 1b. Android Digital Asset Links untuk Deep Linking & Google Play App Indexing
    if (pathname === '/.well-known/assetlinks.json') {
      return sendJson(res, 200, [
        {
          relation: ['delegate_permission/common.handle_all_urls'],
          target: {
            namespace: 'android_app',
            package_name: 'com.zantech.mengaji',
            sha256_cert_fingerprints: [
              '10:B5:02:C1:84:6D:A3:47:84:9C:9F:DB:4D:04:47:C0:E0:E6:8B:32:DB:49:53:6A:90:C1:C8:92:E7:32:12:1C',
              '8A:63:B4:E7:6E:53:D0:E1:5B:38:CE:EB:64:13:3B:7E:C4:67:38:AD:B7:8C:2F:6C:B5:7D:EA:85:5E:FD:96:70',
            ],
          },
        },
      ]);
    }

    // 1c. Robots.txt untuk SEO Crawler
    if (pathname === '/robots.txt') {
      const robots = `User-agent: *\nAllow: /\nSitemap: ${PUBLIC_BASE_URL}/sitemap.xml\n`;
      res.writeHead(200, { 'Content-Type': 'text/plain; charset=utf-8' });
      return res.end(robots);
    }

    // 1d. Dynamic XML Sitemap (114 Surah + 10 Topik Tematik + Ayat Populer)
    if (pathname === '/sitemap.xml') {
      const urls = [
        `${PUBLIC_BASE_URL}/portal`,
      ];
      for (const t of DEFAULT_TOPICS) {
        urls.push(`${PUBLIC_BASE_URL}/topik/${t.id}`);
      }
      for (let s = 1; s <= 114; s++) {
        urls.push(`${PUBLIC_BASE_URL}/surah/${s}`);
      }
      // Ayat populer dengan volume pencarian tinggi di Google Indonesia
      const popularAyahs = [
        [2, 255], [2, 285], [2, 286], [18, 1], [18, 10],
        [36, 1], [67, 1], [55, 13], [56, 1], [65, 2],
        [65, 3], [94, 5], [94, 6], [13, 28], [39, 53],
      ];
      for (const [s, a] of popularAyahs) {
        urls.push(`${PUBLIC_BASE_URL}/qs/${s}/${a}`);
      }
      const xml =
        `<?xml version="1.0" encoding="UTF-8"?>\n` +
        `<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n` +
        urls
          .map(
            (u) =>
              `  <url><loc>${u}</loc><changefreq>weekly</changefreq><priority>0.8</priority></url>`
          )
          .join('\n') +
        `\n</urlset>`;
      res.writeHead(200, {
        'Content-Type': 'application/xml; charset=utf-8',
        'Cache-Control': 'public, max-age=86400',
      });
      return res.end(xml);
    }

    // 1e. Portal Web SEO Utama (SSR Landing Page)
    if (pathname === '/portal' || (pathname === '/' && (req.headers.accept || '').includes('text/html'))) {
      const chaptersData = await getOrFetchChapters();
      const chapters = chaptersData.chapters || [];
      const topicsHtml = DEFAULT_TOPICS.map(
        (t) =>
          `<a class="surah-item" href="${PUBLIC_BASE_URL}/topik/${t.id}">` +
          `<span>${t.emoji} <strong>${escapeHtml(t.title)}</strong></span>` +
          `<span class="badge">${t.references.length} Ayat</span></a>`
      ).join('');
      const surahsHtml = chapters
        .map((c) => {
          const tr = (c.translated_name && c.translated_name.name) || c.name_simple;
          return (
            `<a class="surah-item" href="${PUBLIC_BASE_URL}/surah/${c.id}">` +
            `<div><strong>${c.id}. ${escapeHtml(c.name_simple)}</strong>` +
            `<div style="font-size:0.8rem;color:var(--muted);">${escapeHtml(tr)} • ${c.verses_count} Ayat</div></div>` +
            `<div class="arabic" style="font-size:1.4rem;margin:0;">${escapeHtml(c.name_arabic)}</div></a>`
          );
        })
        .join('');

      const html = renderSeoLayout({
        title: 'Mengaji: Al-Qur\'an 30 Juz Digital, Tajwid Berwarna, Jadwal Sholat & Arah Kiblat',
        description:
          'Baca Al-Qur\'an 30 Juz lengkap 114 Surah dengan terjemahan Bahasa Indonesia, tajwid berwarna, murottal audio, pencarian ayat berdasarkan suasana hati, jadwal sholat & alarm adzan.',
        canonicalPath: '/portal',
        deepLinkPath: '/quran',
        bodyHtml: `
          <section class="hero">
            <span class="badge">Aplikasi Muslim #1 Indonesia • Gratis & Bebas Iklan</span>
            <h1 style="margin:12px 0 8px;">Mengaji: Al-Qur'an Digital 30 Juz, Tajwid Berwarna, Adzan & Kiblat</h1>
            <p style="color:var(--muted);margin-bottom:18px;">
              Baca Al-Qur'an lebih khusyuk dengan hukum tajwid interaktif, terjemahan resmi Bahasa Indonesia, audio murottal qari internasional, pengingat adzan akurat, kompas kiblat, dan peta masjid terdekat.
            </p>
            <a class="btn" href="${PLAY_STORE_URL}">⭐ Download Mengaji di Google Play Store</a>
          </section>

          <h2>💡 Temukan Jawaban Al-Qur'an Sesuai Suasana Hatimu</h2>
          <div class="grid">${topicsHtml}</div>

          <h2 style="margin-top:28px;">📖 Daftar Lengkap 114 Surah Al-Qur'an (30 Juz)</h2>
          <div class="grid">${surahsHtml}</div>
        `,
      });
      return sendHtml(res, 200, html);
    }

    // 1f. Halaman SSR Detail Surah (/surah/:number)
    const surahSeoMatch = pathname.match(/^\/surah\/(\d+)$/);
    if (surahSeoMatch) {
      const surahNum = parseInt(surahSeoMatch[1], 10);
      if (surahNum < 1 || surahNum > 114) {
        return sendJson(res, 404, { error: 'Surah tidak ditemukan (1-114)' });
      }
      const [chaptersData, versesData] = await Promise.all([
        getOrFetchChapters(),
        getOrFetchSurahVerses(surahNum),
      ]);
      const chapter = (chaptersData.chapters || []).find((c) => c.id === surahNum) || {
        id: surahNum,
        name_simple: `Surah ${surahNum}`,
        name_arabic: '',
        verses_count: (versesData.verses || []).length,
      };
      const trName = (chapter.translated_name && chapter.translated_name.name) || chapter.name_simple;
      const versesHtml = (versesData.verses || [])
        .map((v) => {
          const tr = (v.translations && v.translations[0] && stripHtml(v.translations[0].text)) || '';
          return `
            <article class="ayah-card" id="ayat-${v.verse_number}">
              <div class="ayah-header">
                <a href="${PUBLIC_BASE_URL}/qs/${surahNum}/${v.verse_number}"><strong>QS. ${escapeHtml(chapter.name_simple)} (${surahNum}): ${v.verse_number}</strong></a>
                <span>Juz ${v.juz_number || 1} • Hal ${v.page_number || 1}</span>
              </div>
              <div class="arabic" lang="ar" dir="rtl">${escapeHtml(v.text_uthmani)}</div>
              <p style="margin:8px 0 0;color:var(--muted);">${escapeHtml(tr)}</p>
            </article>
          `;
        })
        .join('');

      const html = renderSeoLayout({
        title: `Surah ${chapter.name_simple} (${trName}) Lengkap ${chapter.verses_count} Ayat Arab & Artinya | Mengaji`,
        description: `Baca Surah ${chapter.name_simple} (${trName}) lengkap ${chapter.verses_count} ayat tulisan Arab Uthmani, terjemahan Bahasa Indonesia, tajwid berwarna, dan audio murottal di Aplikasi Mengaji.`,
        canonicalPath: `/surah/${surahNum}`,
        deepLinkPath: `/surah/${surahNum}`,
        keywords: `surah ${chapter.name_simple.toLowerCase()}, qs ${chapter.name_simple.toLowerCase()}, ${trName.toLowerCase()}, bacaan surah ${chapter.name_simple.toLowerCase()} arab dan artinya, mengaji`,
        bodyHtml: `
          <nav style="margin:16px 0;font-size:0.9rem;">
            <a href="${PUBLIC_BASE_URL}/portal">← Daftar 114 Surah</a>
          </nav>
          <section class="hero">
            <div style="display:flex;justify-content:space-between;align-items:center;flex-wrap:wrap;gap:12px;">
              <div>
                <span class="badge">Surah ke-${surahNum} • ${chapter.verses_count} Ayat</span>
                <h1 style="margin:8px 0 4px;">Surah ${escapeHtml(chapter.name_simple)} (${escapeHtml(trName)})</h1>
                <p style="margin:0;color:var(--muted);">Teks Al-Qur'an Uthmani dan Terjemahan Bahasa Indonesia</p>
              </div>
              <div class="arabic" style="font-size:2.4rem;margin:0;">${escapeHtml(chapter.name_arabic)}</div>
            </div>
          </section>
          ${versesHtml}
        `,
      });
      return sendHtml(res, 200, html);
    }

    // 1g. Halaman SSR Detail Per Ayat (/qs/:surah/:ayah) - Untuk Share WhatsApp/Sosmed & Long-Tail SEO
    const ayahSeoMatch = pathname.match(/^\/qs\/(\d+)\/(\d+)$/);
    if (ayahSeoMatch) {
      const surahNum = parseInt(ayahSeoMatch[1], 10);
      const ayahNum = parseInt(ayahSeoMatch[2], 10);
      if (surahNum < 1 || surahNum > 114) {
        return sendJson(res, 404, { error: 'Surah tidak ditemukan' });
      }
      const [chaptersData, versesData] = await Promise.all([
        getOrFetchChapters(),
        getOrFetchSurahVerses(surahNum),
      ]);
      const chapter = (chaptersData.chapters || []).find((c) => c.id === surahNum) || {
        id: surahNum,
        name_simple: `Surah ${surahNum}`,
        name_arabic: '',
        verses_count: 1,
      };
      const verse = (versesData.verses || []).find((v) => v.verse_number === ayahNum);
      if (!verse) {
        return sendJson(res, 404, { error: 'Ayat tidak ditemukan' });
      }
      const tr = (verse.translations && verse.translations[0] && stripHtml(verse.translations[0].text)) || '';
      const shortTr = tr.length > 145 ? `${tr.slice(0, 142)}...` : tr;

      const html = renderSeoLayout({
        title: `QS. ${chapter.name_simple} (${surahNum}) Ayat ${ayahNum} - Arab, Arti & Terjemahan | Mengaji`,
        description: `QS. ${chapter.name_simple} ${surahNum}:${ayahNum} — "${shortTr}" Baca teks Arab, hukum tajwid berwarna, dan dengarkan murottal di Aplikasi Mengaji.`,
        canonicalPath: `/qs/${surahNum}/${ayahNum}`,
        deepLinkPath: `/qs/${surahNum}/${ayahNum}`,
        keywords: `qs ${chapter.name_simple.toLowerCase()} ayat ${ayahNum}, surah ${chapter.name_simple.toLowerCase()} ${surahNum}:${ayahNum}, arti surah ${chapter.name_simple.toLowerCase()} ayat ${ayahNum}, mengaji`,
        bodyHtml: `
          <nav style="margin:16px 0;font-size:0.9rem;">
            <a href="${PUBLIC_BASE_URL}/surah/${surahNum}">← Lihat Seluruh Surah ${escapeHtml(chapter.name_simple)}</a>
          </nav>
          <article class="hero">
            <span class="badge">QS. ${escapeHtml(chapter.name_simple)} (${surahNum}): Ayat ${ayahNum}</span>
            <h1 style="margin:12px 0 8px;">Surah ${escapeHtml(chapter.name_simple)} Ayat ${ayahNum}</h1>
            <div class="arabic" lang="ar" dir="rtl" style="font-size:2.3rem;">${escapeHtml(verse.text_uthmani)}</div>
            <p style="font-size:1.08rem;margin:16px 0;">"${escapeHtml(tr)}"</p>
            <div style="display:flex;gap:12px;flex-wrap:wrap;margin-top:20px;">
              ${ayahNum > 1 ? `<a class="badge" href="${PUBLIC_BASE_URL}/qs/${surahNum}/${ayahNum - 1}">← Ayat ${ayahNum - 1}</a>` : ''}
              ${ayahNum < chapter.verses_count ? `<a class="badge" href="${PUBLIC_BASE_URL}/qs/${surahNum}/${ayahNum + 1}">Ayat ${ayahNum + 1} →</a>` : ''}
              <a class="badge" href="${PUBLIC_BASE_URL}/surah/${surahNum}#ayat-${ayahNum}">Buka Konteks Surah Penuh</a>
            </div>
          </article>
        `,
      });
      return sendHtml(res, 200, html);
    }

    // 1h. Halaman SSR Topik Tematik (/topik/:id)
    const topicSeoMatch = pathname.match(/^\/topik\/([a-z0-9_-]+)$/);
    if (topicSeoMatch) {
      const topicId = topicSeoMatch[1];
      const topic = DEFAULT_TOPICS.find((t) => t.id === topicId);
      if (!topic) {
        return sendJson(res, 404, { error: 'Topik tidak ditemukan' });
      }
      const chaptersData = await getOrFetchChapters();
      const chapterMap = {};
      for (const c of chaptersData.chapters || []) chapterMap[c.id] = c;

      const cards = await Promise.all(
        topic.references.map(async (ref) => {
          const versesData = await getOrFetchSurahVerses(ref.surahNumber);
          const verse = (versesData.verses || []).find((v) => v.verse_number === ref.ayahNumber);
          const ch = chapterMap[ref.surahNumber] || { name_simple: `Surah ${ref.surahNumber}` };
          if (!verse) return '';
          const tr = (verse.translations && verse.translations[0] && stripHtml(verse.translations[0].text)) || '';
          return `
            <article class="ayah-card">
              <div class="ayah-header">
                <a href="${PUBLIC_BASE_URL}/qs/${ref.surahNumber}/${ref.ayahNumber}">
                  <strong>QS. ${escapeHtml(ch.name_simple)} (${ref.surahNumber}): ${ref.ayahNumber}</strong>
                </a>
                <span class="badge">${escapeHtml(ref.note)}</span>
              </div>
              <div class="arabic" lang="ar" dir="rtl">${escapeHtml(verse.text_uthmani)}</div>
              <p style="margin:8px 0 0;color:var(--muted);">${escapeHtml(tr)}</p>
            </article>
          `;
        })
      );

      const html = renderSeoLayout({
        title: `Ayat Al-Qur'an Tentang ${topic.title} Beserta Arti & Penjelasannya | Mengaji`,
        description: `Kumpulan ayat-ayat Al-Qur'an pilihan saat merasa ${topic.keywords.slice(0, 5).join(', ')} lengkap dengan teks Arab dan terjemahan Bahasa Indonesia di Aplikasi Mengaji.`,
        canonicalPath: `/topik/${topic.id}`,
        deepLinkPath: `/topik/${topic.id}`,
        keywords: topic.keywords.map((k) => `ayat al quran tentang ${k}`).join(', '),
        bodyHtml: `
          <nav style="margin:16px 0;font-size:0.9rem;">
            <a href="${PUBLIC_BASE_URL}/portal">← Kembali ke Beranda Mengaji</a>
          </nav>
          <section class="hero">
            <span class="badge">Temukan Jawaban Al-Qur'an</span>
            <h1 style="margin:10px 0 6px;">${topic.emoji} Ayat Al-Qur'an Saat ${escapeHtml(topic.title)}</h1>
            <p style="margin:0;color:var(--muted);">Kata kunci terkait: ${escapeHtml(topic.keywords.join(', '))}</p>
          </section>
          ${cards.join('')}
        `,
      });
      return sendHtml(res, 200, html);
    }

    if (pathname === '/') {
      return sendJson(res, 200, {
        status: 'ok',
        service: 'mengaji-vps-gateway',
        publicBaseUrl: PUBLIC_BASE_URL,
        portalUrl: `${PUBLIC_BASE_URL}/portal`,
        stats,
      });
    }

    // 2. Endpoint OTA Dataset Manifest
    if (pathname === '/datasets/manifest.json') {
      const manifestPath = path.join(DIRS.datasets, 'manifest.json');
      if (!fs.existsSync(manifestPath)) {
        return sendJson(res, 503, {
          status: 'building',
          progress: stats.datasetProgress,
          message: 'Paket dataset sedang disiapkan oleh server VPS',
        });
      }
      const raw = await fsp.readFile(manifestPath, 'utf8');
      res.writeHead(200, {
        'Content-Type': 'application/json; charset=utf-8',
        'Cache-Control': 'public, max-age=300',
        'Access-Control-Allow-Origin': '*',
      });
      return res.end(raw);
    }

    // 3. Endpoint Unduh File ZIP OTA Dataset (quran_v4_id.zip)
    if (pathname === '/datasets/quran_v4_id.zip') {
      const zipPath = path.join(DIRS.datasets, 'quran_v4_id.zip');
      if (!fs.existsSync(zipPath)) {
        return sendJson(res, 503, {
          status: 'building',
          progress: stats.datasetProgress,
          message: 'File quran_v4_id.zip sedang dibangun',
        });
      }
      const stat = await fsp.stat(zipPath);
      res.writeHead(200, {
        'Content-Type': 'application/zip',
        'Content-Length': stat.size,
        'Cache-Control': 'public, max-age=86400',
        'Access-Control-Allow-Origin': '*',
      });
      if (req.method === 'HEAD') return res.end();
      return fs.createReadStream(zipPath).pipe(res);
    }

    // 4. Endpoint Topik Kurasi Dinamis ("Temukan Jawaban")
    if (pathname === '/api/v1/topics') {
      const raw = await fsp.readFile(TOPICS_FILE, 'utf8');
      res.writeHead(200, {
        'Content-Type': 'application/json; charset=utf-8',
        'Cache-Control': 'public, max-age=300',
        'Access-Control-Allow-Origin': '*',
      });
      return res.end(raw);
    }

    // 5. Endpoint Proxy & Cache Quran.com API v4
    if (pathname === '/api/v1/quran/chapters') {
      const data = await getOrFetchChapters();
      return sendJson(res, 200, data, { 'Cache-Control': 'public, max-age=86400' });
    }

    const versesMatch = pathname.match(/^\/api\/v1\/quran\/verses\/by_chapter\/(\d+)$/);
    if (versesMatch) {
      const surahNumber = parseInt(versesMatch[1], 10);
      if (surahNumber < 1 || surahNumber > 114) {
        return sendJson(res, 400, { error: 'Nomor surah tidak valid (1-114)' });
      }
      const data = await getOrFetchSurahVerses(surahNumber);
      return sendJson(res, 200, data, { 'Cache-Control': 'public, max-age=86400' });
    }

    if (pathname === '/api/v1/quran/quran/verses/uthmani_tajweed') {
      const surahNumber = parseInt(parsedUrl.searchParams.get('chapter_number') || '0', 10);
      if (surahNumber < 1 || surahNumber > 114) {
        return sendJson(res, 400, { error: 'Parameter chapter_number tidak valid (1-114)' });
      }
      const data = await getOrFetchSurahTajweed(surahNumber);
      return sendJson(res, 200, data, { 'Cache-Control': 'public, max-age=86400' });
    }

    // 6. Endpoint Proxy & Cache Jadwal Sholat MyQuran v2
    if (pathname === '/api/v1/sholat/kota/semua') {
      const cacheFile = path.join(DIRS.sholatCache, 'kota_semua.json');
      const cached = await readCacheFile(cacheFile, 30 * 24 * 3600 * 1000);
      if (cached && !cached.isExpired) {
        stats.cacheHits++;
        return sendJson(res, 200, cached.data, { 'Cache-Control': 'public, max-age=86400' });
      }
      stats.cacheMisses++;
      const upstream = await fetchWithTimeout('https://api.myquran.com/v2/sholat/kota/semua');
      if (!upstream.ok) {
        if (cached) return sendJson(res, 200, cached.data);
        return sendJson(res, 502, { status: false, message: 'Gagal memuat daftar kota dari upstream' });
      }
      const data = await upstream.json();
      await writeCacheFile(cacheFile, data);
      return sendJson(res, 200, data, { 'Cache-Control': 'public, max-age=86400' });
    }

    const jadwalMatch = pathname.match(/^\/api\/v1\/sholat\/jadwal\/(\d{1,6})\/(\d{4})\/(\d{1,2})\/(\d{1,2})$/);
    if (jadwalMatch) {
      const [, cityId, y, m, d] = jadwalMatch;
      const yearNum = parseInt(y, 10);
      const monthNum = parseInt(m, 10);
      const dayNum = parseInt(d, 10);
      if (yearNum < 2000 || yearNum > 2100 || monthNum < 1 || monthNum > 12 || dayNum < 1 || dayNum > 31) {
        return sendJson(res, 400, { status: false, message: 'Parameter tanggal tidak valid' });
      }
      const paddedM = m.padStart(2, '0');
      const paddedD = d.padStart(2, '0');
      const cacheFile = path.join(DIRS.sholatCache, `jadwal_${cityId}_${y}_${paddedM}_${paddedD}.json`);
      const cached = await readCacheFile(cacheFile, 30 * 24 * 3600 * 1000);
      if (cached && !cached.isExpired) {
        stats.cacheHits++;
        return sendJson(res, 200, cached.data, { 'Cache-Control': 'public, max-age=86400' });
      }
      stats.cacheMisses++;
      const upstream = await fetchWithTimeout(
        `https://api.myquran.com/v2/sholat/jadwal/${encodeURIComponent(cityId)}/${y}/${paddedM}/${paddedD}`
      );
      if (!upstream.ok) {
        if (cached) return sendJson(res, 200, cached.data);
        return sendJson(res, 502, { status: false, message: 'Gagal memuat jadwal sholat dari upstream' });
      }
      const data = await upstream.json();
      await writeCacheFile(cacheFile, data);
      return sendJson(res, 200, data, { 'Cache-Control': 'public, max-age=86400' });
    }

    const jadwalMonthMatch = pathname.match(/^\/api\/v1\/sholat\/jadwal\/(\d{1,6})\/(\d{4})\/(\d{1,2})$/);
    if (jadwalMonthMatch) {
      const [, cityId, y, m] = jadwalMonthMatch;
      const yearNum = parseInt(y, 10);
      const monthNum = parseInt(m, 10);
      if (yearNum < 2000 || yearNum > 2100 || monthNum < 1 || monthNum > 12) {
        return sendJson(res, 400, { status: false, message: 'Parameter bulan/tahun tidak valid' });
      }
      const paddedM = m.padStart(2, '0');
      const cacheFile = path.join(DIRS.sholatCache, `jadwal_bulan_${cityId}_${y}_${paddedM}.json`);
      const cached = await readCacheFile(cacheFile, 30 * 24 * 3600 * 1000);
      if (cached && !cached.isExpired) {
        stats.cacheHits++;
        return sendJson(res, 200, cached.data, { 'Cache-Control': 'public, max-age=86400' });
      }
      stats.cacheMisses++;
      const upstream = await fetchWithTimeout(
        `https://api.myquran.com/v2/sholat/jadwal/${encodeURIComponent(cityId)}/${y}/${paddedM}`
      );
      if (!upstream.ok) {
        if (cached) return sendJson(res, 200, cached.data);
        return sendJson(res, 502, { status: false, message: 'Gagal memuat jadwal sholat bulanan dari upstream' });
      }
      const data = await upstream.json();
      await writeCacheFile(cacheFile, data);
      return sendJson(res, 200, data, { 'Cache-Control': 'public, max-age=86400' });
    }

    // 7. Endpoint Geohash Proxy Pencarian Masjid Terdekat (Overpass API)
    if (pathname === '/api/v1/mosques') {
      const lat = parseFloat(parsedUrl.searchParams.get('lat') || '');
      const lng = parseFloat(parsedUrl.searchParams.get('lng') || '');
      const rawRadius = parseInt(parsedUrl.searchParams.get('radius') || '3000', 10);
      const radius = Number.isNaN(rawRadius) ? 3000 : Math.min(Math.max(rawRadius, 100), 15000);
      if (!isValidLatLng(lat, lng)) {
        return sendJson(res, 400, { error: 'Parameter lat dan lng tidak valid' });
      }
      const result = await getNearbyMosquesCached(lat, lng, radius);
      return sendJson(res, 200, result.data, {
        'X-Cache-Source': result.source,
        'Cache-Control': 'public, max-age=3600',
      });
    }

    // 8. Endpoint Proxy Rute Navigasi Masjid (OSRM)
    if (pathname === '/api/v1/mosques/route') {
      const startLat = parseFloat(parsedUrl.searchParams.get('startLat') || '');
      const startLng = parseFloat(parsedUrl.searchParams.get('startLng') || '');
      const endLat = parseFloat(parsedUrl.searchParams.get('endLat') || '');
      const endLng = parseFloat(parsedUrl.searchParams.get('endLng') || '');
      if (!isValidLatLng(startLat, startLng) || !isValidLatLng(endLat, endLng)) {
        return sendJson(res, 400, { error: 'Parameter koordinat rute tidak valid' });
      }
      const osrmUrl =
        `https://router.project-osrm.org/route/v1/driving/` +
        `${startLng},${startLat};${endLng},${endLat}?overview=full&geometries=geojson`;
      const upstream = await fetchWithTimeout(osrmUrl, {}, 10000);
      if (!upstream.ok) {
        return sendJson(res, 502, { error: 'Gagal memuat rute dari OSRM' });
      }
      const data = await upstream.json();
      return sendJson(res, 200, data, { 'Cache-Control': 'public, max-age=3600' });
    }

    return sendJson(res, 404, { error: 'Endpoint tidak ditemukan', path: pathname });
  } catch (err) {
    console.error(`[Error] ${req.method} ${pathname}:`, err.message);
    return sendJson(res, 500, { error: 'Terjadi kesalahan internal server' });
  }
});

server.listen(PORT, '0.0.0.0', () => {
  console.log(`[Mengaji VPS Gateway] Berjalan di port ${PORT} (Base URL: ${PUBLIC_BASE_URL})`);
  if (AUTO_BUILD_DATASET) {
    setTimeout(() => {
      ensureOtaDatasetPackage();
    }, 1000);
  }
});
