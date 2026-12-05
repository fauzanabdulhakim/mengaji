import 'package:equatable/equatable.dart';

class Surah extends Equatable {
  final int number;
  final String nameArabic;
  final String nameTransliteration;
  final String nameTranslation;
  final int numberOfAyahs;
  final String revelationType;
  const Surah({
    required this.number,
    required this.nameArabic,
    required this.nameTransliteration,
    required this.nameTranslation,
    required this.numberOfAyahs,
    required this.revelationType,
  });
  @override
  List<Object?> get props => [
    number,
    nameArabic,
    nameTransliteration,
    nameTranslation,
    numberOfAyahs,
    revelationType,
  ];
}

class Ayah extends Equatable {
  final int number;
  final int surahNumber;
  final String textArabic;
  final String textUthmani;
  final int juzNumber;
  final int pageNumber;
  final TajweedData? tajweedData;
  final String? translation;
  const Ayah({
    required this.number,
    required this.surahNumber,
    required this.textArabic,
    required this.textUthmani,
    required this.juzNumber,
    required this.pageNumber,
    this.tajweedData,
    this.translation,
  });
  @override
  List<Object?> get props => [
    number,
    surahNumber,
    textArabic,
    textUthmani,
    juzNumber,
    pageNumber,
    tajweedData,
    translation,
  ];
}

class AyahBookmark extends Equatable {
  final Surah surah;
  final int ayahNumber;
  final int createdAt;

  const AyahBookmark({
    required this.surah,
    required this.ayahNumber,
    required this.createdAt,
  });

  @override
  List<Object?> get props => [surah, ayahNumber, createdAt];
}

class SurahBookmark extends Equatable {
  final Surah surah;
  final int createdAt;

  const SurahBookmark({required this.surah, required this.createdAt});

  @override
  List<Object?> get props => [surah, createdAt];
}

class AudioEdition extends Equatable {
  final String id;
  final String name;
  final String? englishName;
  final String? originalName;

  const AudioEdition({
    required this.id,
    required this.name,
    this.englishName,
    this.originalName,
  });

  @override
  List<Object?> get props => [id, name, englishName, originalName];
}

class TajweedData extends Equatable {
  final List<TajweedMark> marks;
  const TajweedData({required this.marks});
  @override
  List<Object?> get props => [marks];
}

class TajweedMark extends Equatable {
  final int startIndex;
  final int endIndex;
  final TajweedType type;
  final String explanation;
  const TajweedMark({
    required this.startIndex,
    required this.endIndex,
    required this.type,
    required this.explanation,
  });
  @override
  List<Object?> get props => [startIndex, endIndex, type, explanation];
}

enum TajweedType {
  ikhfa,
  idgham,
  iqlab,
  ghunnah,
  qalqalah,
  mad,
  madWajib,
  madJaiz,
  madLazim,
}
