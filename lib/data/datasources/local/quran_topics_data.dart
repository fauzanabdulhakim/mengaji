import 'package:equatable/equatable.dart';

class TopicAyahReference extends Equatable {
  final int surahNumber;
  final int ayahNumber;
  final String note;

  const TopicAyahReference({
    required this.surahNumber,
    required this.ayahNumber,
    this.note = '',
  });

  @override
  List<Object?> get props => [surahNumber, ayahNumber, note];
}

class QuranTopic extends Equatable {
  final String id;
  final String title;
  final String emoji;
  final List<String> keywords;
  final List<TopicAyahReference> references;

  const QuranTopic({
    required this.id,
    required this.title,
    required this.emoji,
    required this.keywords,
    required this.references,
  });

  @override
  List<Object?> get props => [id, title, emoji, keywords, references];
}

const List<QuranTopic> quranTopicsData = [
  QuranTopic(
    id: 'sedih',
    title: 'Sedih & Gelisah',
    emoji: '😢',
    keywords: [
      'sedih',
      'gelisah',
      'nangis',
      'kecewa',
      'galau',
      'sakit hati',
      'depresi',
    ],
    references: [
      TopicAyahReference(
        surahNumber: 13,
        ayahNumber: 28,
        note: 'Hanya dengan mengingat Allah hati menjadi tenteram',
      ),
      TopicAyahReference(
        surahNumber: 9,
        ayahNumber: 40,
        note: 'Jangan bersedih, sesungguhnya Allah bersama kita',
      ),
      TopicAyahReference(
        surahNumber: 2,
        ayahNumber: 277,
        note: 'Mereka tidak akan merasa takut dan tidak bersedih',
      ),
    ],
  ),
  QuranTopic(
    id: 'takut',
    title: 'Takut & Cemas',
    emoji: '😰',
    keywords: ['takut', 'cemas', 'khawatir', 'panik', 'anxiety'],
    references: [
      TopicAyahReference(
        surahNumber: 2,
        ayahNumber: 38,
        note: 'Tidak ada rasa takut pada mereka dan tidak bersedih hati',
      ),
      TopicAyahReference(
        surahNumber: 3,
        ayahNumber: 173,
        note: 'Cukuplah Allah menjadi Penolong kami',
      ),
    ],
  ),
  QuranTopic(
    id: 'kesulitan',
    title: 'Menghadapi Kesulitan',
    emoji: '🧗',
    keywords: ['sulit', 'susah', 'berat', 'beban', 'masalah', 'ujian'],
    references: [
      TopicAyahReference(
        surahNumber: 94,
        ayahNumber: 5,
        note: 'Bersama kesulitan ada kemudahan',
      ),
      TopicAyahReference(
        surahNumber: 94,
        ayahNumber: 6,
        note: 'Sesungguhnya bersama kesulitan ada kemudahan',
      ),
      TopicAyahReference(
        surahNumber: 2,
        ayahNumber: 286,
        note: 'Allah tidak membebani seseorang melainkan sesuai kesanggupan',
      ),
    ],
  ),
  QuranTopic(
    id: 'putus_asa',
    title: 'Putus Asa',
    emoji: '😞',
    keywords: ['putus asa', 'menyerah', 'gagal', 'hopeless'],
    references: [
      TopicAyahReference(
        surahNumber: 39,
        ayahNumber: 53,
        note: 'Jangan berputus asa dari rahmat Allah',
      ),
      TopicAyahReference(
        surahNumber: 12,
        ayahNumber: 87,
        note: 'Jangan kamu berputus asa dari rahmat Allah',
      ),
    ],
  ),
  QuranTopic(
    id: 'marah',
    title: 'Marah & Emosi',
    emoji: '😡',
    keywords: ['marah', 'emosi', 'kesal', 'dendam', 'benci'],
    references: [
      TopicAyahReference(
        surahNumber: 3,
        ayahNumber: 134,
        note: 'Orang yang menahan amarahnya dan memaafkan orang lain',
      ),
      TopicAyahReference(
        surahNumber: 42,
        ayahNumber: 37,
        note: 'Apabila mereka marah mereka memberi maaf',
      ),
    ],
  ),
  QuranTopic(
    id: 'syukur',
    title: 'Bersyukur',
    emoji: '🤲',
    keywords: ['syukur', 'terima kasih', 'bahagia', 'senang', 'nikmat'],
    references: [
      TopicAyahReference(
        surahNumber: 14,
        ayahNumber: 7,
        note: 'Jika kamu bersyukur, pasti Kami akan menambah nikmat-Ku',
      ),
      TopicAyahReference(
        surahNumber: 2,
        ayahNumber: 152,
        note: 'Ingatlah kepada-Ku, Aku pun ingat kepadamu',
      ),
    ],
  ),
  QuranTopic(
    id: 'sabar',
    title: 'Kesabaran',
    emoji: '🧘',
    keywords: ['sabar', 'tabah', 'tahan', 'ikhlas'],
    references: [
      TopicAyahReference(
        surahNumber: 2,
        ayahNumber: 153,
        note: 'Mohonlah pertolongan dengan sabar dan shalat',
      ),
      TopicAyahReference(
        surahNumber: 2,
        ayahNumber: 45,
        note: 'Jadikanlah sabar dan shalat sebagai penolongmu',
      ),
    ],
  ),
  QuranTopic(
    id: 'jodoh',
    title: 'Jodoh & Pasangan',
    emoji: '💑',
    keywords: ['jodoh', 'nikah', 'pasangan', 'cinta', 'suami', 'istri'],
    references: [
      TopicAyahReference(
        surahNumber: 30,
        ayahNumber: 21,
        note: 'Dia menciptakan pasangan-pasangan untukmu dari jenismu sendiri',
      ),
      TopicAyahReference(
        surahNumber: 24,
        ayahNumber: 26,
        note: 'Wanita-wanita yang baik adalah untuk laki-laki yang baik',
      ),
    ],
  ),
  QuranTopic(
    id: 'orangtua',
    title: 'Orang Tua',
    emoji: '👨‍👩‍👧',
    keywords: [
      'orangtua',
      'ibu',
      'bapak',
      'ayah',
      'bunda',
      'mama',
      'papa',
      'birrul walidain',
    ],
    references: [
      TopicAyahReference(
        surahNumber: 17,
        ayahNumber: 23,
        note: 'Berbuat baiklah kepada kedua orang tua',
      ),
      TopicAyahReference(
        surahNumber: 31,
        ayahNumber: 14,
        note: 'Berterimakasihlah kepada-Ku dan kepada dua orang ibu bapakmu',
      ),
    ],
  ),
  QuranTopic(
    id: 'maaf',
    title: 'Memaafkan',
    emoji: '🤝',
    keywords: ['maaf', 'dosa', 'taubat', 'ampun', 'salah'],
    references: [
      TopicAyahReference(
        surahNumber: 7,
        ayahNumber: 199,
        note:
            'Jadilah engkau pemaaf dan suruhlah orang mengerjakan yang ma\'ruf',
      ),
    ],
  ),
];
