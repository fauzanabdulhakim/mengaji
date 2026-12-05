import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:mengaji/core/constants/api_constants.dart';
import 'package:mengaji/domain/entities/quran.dart';

class QuranRemoteDataSource {
  static const String _vpsBaseUrl = kVpsQuranApiBaseUrl;
  static const String _fallbackBaseUrl = kPublicQuranApiBaseUrl;
  static const int _defaultPerPage = 300;
  static const int _translationResourceIdId = 33; // Indonesian translation
  static const Duration _timeout = Duration(seconds: 10);

  final http.Client _client;

  QuranRemoteDataSource({http.Client? client})
    : _client = client ?? http.Client();

  Future<http.Response> _getWithFallback(String relativePath) async {
    try {
      final vpsUri = Uri.parse('$_vpsBaseUrl$relativePath');
      final resp = await _client.get(vpsUri).timeout(_timeout);
      if (resp.statusCode == 200) {
        return resp;
      }
    } catch (_) {
      // Lanjut fallback ke API publik jika VPS gagal dihubungi
    }
    final fallbackUri = Uri.parse('$_fallbackBaseUrl$relativePath');
    return _client.get(fallbackUri).timeout(_timeout);
  }

  Future<List<Surah>> fetchSurahs() async {
    final resp = await _getWithFallback('/chapters?language=id');
    if (resp.statusCode != 200) {
      throw Exception('Gagal memuat daftar surah (${resp.statusCode})');
    }
    final Map<String, dynamic> body =
        jsonDecode(resp.body) as Map<String, dynamic>;
    final List<dynamic> chapters = body['chapters'] as List<dynamic>;
    return chapters
        .map((e) => _mapChapter(e as Map<String, dynamic>))
        .toList(growable: false);
  }

  Future<Surah> fetchSurah(int number) async {
    final surahs = await fetchSurahs();
    return surahs.firstWhere(
      (s) => s.number == number,
      orElse: () => throw StateError('Surah not found: $number'),
    );
  }

  Future<List<Ayah>> fetchAyahsBySurah(int surahNumber) async {
    final plainPath =
        '/verses/by_chapter/$surahNumber'
        '?language=id'
        '&words=false'
        '&page=1'
        '&per_page=$_defaultPerPage'
        '&fields=text_uthmani,juz_number,page_number,chapter_id'
        '&translations=$_translationResourceIdId';
    final tajweedPath =
        '/quran/verses/uthmani_tajweed?chapter_number=$surahNumber';
    final responses = await Future.wait([
      _getWithFallback(plainPath),
      _getWithFallback(tajweedPath),
    ]);
    final respPlain = responses[0];
    final respTajweed = responses[1];
    if (respPlain.statusCode != 200) {
      throw Exception(
        'Gagal memuat ayat untuk surah $surahNumber (${respPlain.statusCode})',
      );
    }
    if (respTajweed.statusCode != 200) {
      throw Exception(
        'Gagal memuat tajwid untuk surah $surahNumber (${respTajweed.statusCode})',
      );
    }
    final Map<String, dynamic> bodyPlain =
        jsonDecode(respPlain.body) as Map<String, dynamic>;
    final Map<String, dynamic> bodyTajweed =
        jsonDecode(respTajweed.body) as Map<String, dynamic>;
    final List<dynamic> versesPlain = bodyPlain['verses'] as List<dynamic>;
    final List<dynamic> versesTajweed = bodyTajweed['verses'] as List<dynamic>;
    final Map<String, String> tajweedByKey = <String, String>{};
    for (final v in versesTajweed) {
      if (v is! Map<String, dynamic>) continue;
      final key = v['verse_key'] as String?;
      final html = v['text_uthmani_tajweed'] as String?;
      if (key == null || html == null) continue;
      tajweedByKey[key] = html;
    }
    return versesPlain
        .map((e) {
          final map = e as Map<String, dynamic>;
          final key = map['verse_key'] as String?;
          final tajweedHtml = key != null ? tajweedByKey[key] : null;
          return _mapVerse(surahNumber, map, tajweedHtml: tajweedHtml);
        })
        .toList(growable: false);
  }

  Future<Ayah> fetchAyah(int surahNumber, int ayahNumber) async {
    final ayahs = await fetchAyahsBySurah(surahNumber);
    return ayahs.firstWhere(
      (a) => a.number == ayahNumber,
      orElse: () =>
          throw StateError('Ayah not found: $surahNumber:$ayahNumber'),
    );
  }

  Future<List<AudioEdition>> fetchAudioEditions() async {
    final uri = Uri.parse(
      'https://api.alquran.cloud/v1/edition?format=audio&language=ar&type=versebyverse',
    );
    final resp = await _client.get(uri).timeout(_timeout);
    if (resp.statusCode != 200) {
      throw Exception('Gagal memuat daftar qari (${resp.statusCode})');
    }
    final Map<String, dynamic> body =
        jsonDecode(resp.body) as Map<String, dynamic>;
    final List<dynamic> data = body['data'] as List<dynamic>;
    return data
        .map((e) => _mapAudioEdition(e as Map<String, dynamic>))
        .toList(growable: false);
  }

  Future<List<String>> fetchSurahAudioEditionIds() async {
    final uri = Uri.parse(
      'https://cdn.islamic.network/quran/info/by-surah/info.json',
    );
    final resp = await _client.get(uri).timeout(_timeout);
    if (resp.statusCode != 200) {
      throw Exception('Gagal memuat daftar qari surah (${resp.statusCode})');
    }
    final dynamic parsed = jsonDecode(resp.body);
    if (parsed is! List) {
      throw Exception('Format data qari surah tidak dikenal');
    }
    final Set<String> ids = <String>{};
    for (final root in parsed) {
      if (root is! Map<String, dynamic>) continue;
      final contents = root['contents'];
      if (contents is! List) continue;
      for (final bitrate in contents) {
        if (bitrate is! Map<String, dynamic>) continue;
        final reciters = bitrate['contents'];
        if (reciters is! List) continue;
        for (final reciter in reciters) {
          if (reciter is! Map<String, dynamic>) continue;
          if (reciter['type'] != 'directory') continue;
          final name = reciter['name'];
          if (name is String && name.isNotEmpty) {
            ids.add(name);
          }
        }
      }
    }
    final list = ids.toList();
    list.sort();
    return list;
  }

  Surah _mapChapter(Map<String, dynamic> json) {
    final id = json['id'] as int;
    final nameArabic = json['name_arabic'] as String;
    final nameSimple = json['name_simple'] as String;
    final versesCount = json['verses_count'] as int;
    final translated =
        (json['translated_name'] as Map<String, dynamic>?)?['name'] as String?;
    final revelationPlace = (json['revelation_place'] as String?) ?? '';
    final lowerPlace = revelationPlace.toLowerCase();
    final revelationType = lowerPlace == 'makkah' ? 'Meccan' : 'Medinan';
    return Surah(
      number: id,
      nameArabic: nameArabic,
      nameTransliteration: nameSimple,
      nameTranslation: translated ?? nameSimple,
      numberOfAyahs: versesCount,
      revelationType: revelationType,
    );
  }

  Ayah _mapVerse(
    int surahNumber,
    Map<String, dynamic> json, {
    String? tajweedHtml,
  }) {
    final verseNumber = json['verse_number'] as int;
    final textUthmani = json['text_uthmani'] as String;
    final juzNumber = json['juz_number'] as int?;
    final pageNumber = json['page_number'] as int?;
    final translations = json['translations'] as List<dynamic>? ?? const [];
    String? translation;
    if (translations.isNotEmpty) {
      final t = translations.first as Map<String, dynamic>;
      final text = t['text'] as String?;
      if (text != null && text.isNotEmpty) {
        translation = _stripHtml(text);
      }
    }
    TajweedData? tajweedData;
    if (tajweedHtml != null && tajweedHtml.isNotEmpty) {
      tajweedData = _parseTajweedFromHtml(textUthmani, tajweedHtml);
    }
    return Ayah(
      number: verseNumber,
      surahNumber: surahNumber,
      textArabic: textUthmani,
      textUthmani: textUthmani,
      juzNumber: (juzNumber ?? 1) - 1,
      pageNumber: pageNumber ?? 1,
      tajweedData: tajweedData,
      translation: translation,
    );
  }

  AudioEdition _mapAudioEdition(Map<String, dynamic> json) {
    final id = json['identifier'] as String;
    final originalName = json['name'] as String?;
    final englishName = json['englishName'] as String?;
    String displayName = id;
    if (englishName != null && englishName.isNotEmpty) {
      displayName = englishName;
    } else if (originalName != null && originalName.isNotEmpty) {
      displayName = originalName;
    }
    return AudioEdition(
      id: id,
      name: displayName,
      englishName: englishName,
      originalName: originalName,
    );
  }

  TajweedData? _parseTajweedFromHtml(String plainText, String html) {
    final marks = <TajweedMark>[];
    final buffer = StringBuffer();
    TajweedType? currentType;
    int? currentStart;
    var i = 0;
    while (i < html.length) {
      final ch = html[i];
      if (ch == '<') {
        final close = html.indexOf('>', i + 1);
        if (close == -1) {
          break;
        }
        final tag = html.substring(i + 1, close).trim();
        final isClosing = tag.startsWith('/');
        final rawName = isClosing ? tag.substring(1) : tag;
        final tagName = rawName.split(RegExp(r'\s+'))[0];
        if (tagName == 'span') {
          final endSpan = html.indexOf('</span>', close + 1);
          if (endSpan == -1) {
            i = close + 1;
          } else {
            i = endSpan + '</span>'.length;
          }
          continue;
        }
        if (tagName != 'tajweed') {
          i = close + 1;
          continue;
        }
        if (!isClosing) {
          var css = '';
          final classIdx = tag.indexOf('class=');
          if (classIdx != -1) {
            var start = classIdx + 'class='.length;
            if (start < tag.length &&
                (tag[start] == '"' || tag[start] == '\'')) {
              final quote = tag[start];
              start++;
              final end = tag.indexOf(quote, start);
              if (end != -1) {
                css = tag.substring(start, end);
              }
            } else {
              final end = tag.indexOf(' ', start);
              css = tag.substring(start, end == -1 ? tag.length : end);
            }
          }
          currentType = _mapTajweedCssToType(css);
          currentStart = buffer.length;
        } else {
          if (currentType != null && currentStart != null) {
            final end = buffer.length;
            if (end > currentStart) {
              marks.add(
                TajweedMark(
                  startIndex: currentStart,
                  endIndex: end,
                  type: currentType,
                  explanation: _tajweedExplanation(currentType),
                ),
              );
            }
          }
          currentType = null;
          currentStart = null;
        }
        i = close + 1;
      } else {
        buffer.write(ch);
        i++;
      }
    }
    if (buffer.toString() != plainText) {
      // Jika tidak sama, tetap gunakan indeks dari buffer untuk pewarnaan.
    }
    if (marks.isEmpty) {
      return null;
    }
    return TajweedData(marks: marks);
  }

  TajweedType? _mapTajweedCssToType(String cssClass) {
    final v = cssClass.trim().toLowerCase();
    if (v.isEmpty) return null;
    if (v.contains('ikhafa')) return TajweedType.ikhfa;
    if (v.contains('idgham')) return TajweedType.idgham;
    if (v.contains('iqlab')) return TajweedType.iqlab;
    if (v.contains('ghunnah')) return TajweedType.ghunnah;
    if (v.contains('qalq')) return TajweedType.qalqalah;
    if (v.contains('madda_normal')) return TajweedType.mad;
    if (v.contains('madda_obligatory')) return TajweedType.madWajib;
    if (v.contains('madda_permissible')) return TajweedType.madJaiz;
    if (v.contains('madda_necessary')) return TajweedType.madLazim;
    return null;
  }

  String _tajweedExplanation(TajweedType type) {
    switch (type) {
      case TajweedType.ikhfa:
        return 'Ikhfa';
      case TajweedType.idgham:
        return 'Idgham';
      case TajweedType.iqlab:
        return 'Iqlab';
      case TajweedType.ghunnah:
        return 'Ghunnah';
      case TajweedType.qalqalah:
        return 'Qalqalah';
      case TajweedType.mad:
        return 'Mad';
      case TajweedType.madWajib:
        return 'Mad wajib';
      case TajweedType.madJaiz:
        return 'Mad jaiz';
      case TajweedType.madLazim:
        return 'Mad lazim';
    }
  }

  String _stripHtml(String text) {
    if (text.isEmpty) return text;
    if (!text.contains('<')) return text;
    final regex = RegExp(r'<[^>]*>', multiLine: true, caseSensitive: false);
    return text.replaceAll(regex, '');
  }
}
