import 'package:flutter_test/flutter_test.dart';
import 'package:mengaji/domain/entities/quran.dart';
import 'package:mengaji/domain/repositories/quran_repository.dart';
import 'package:mengaji/domain/usecases/get_surahs_usecase.dart';

class FakeQuranRepository implements QuranRepository {
  List<Surah> surahsToReturn = [];
  bool wasGetAllSurahsCalled = false;

  @override
  Future<List<Surah>> getAllSurahs() async {
    wasGetAllSurahsCalled = true;
    return surahsToReturn;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('GetSurahsUseCase Unit Test', () {
    late FakeQuranRepository fakeRepo;
    late GetSurahsUseCase useCase;

    setUp(() {
      fakeRepo = FakeQuranRepository();
      useCase = GetSurahsUseCase(fakeRepo);
    });

    test('harus memanggil repository.getAllSurahs() dan mengembalikan data surah', () async {
      final dummySurahs = [
        const Surah(
          number: 1,
          nameArabic: 'الفاتحة',
          nameTransliteration: 'Al-Fatihah',
          nameTranslation: 'Pembukaan',
          numberOfAyahs: 7,
          revelationType: 'Meccan',
        ),
        const Surah(
          number: 2,
          nameArabic: 'البقرة',
          nameTransliteration: 'Al-Baqarah',
          nameTranslation: 'Sapi Betina',
          numberOfAyahs: 286,
          revelationType: 'Medinan',
        ),
      ];

      fakeRepo.surahsToReturn = dummySurahs;

      final result = await useCase();

      expect(fakeRepo.wasGetAllSurahsCalled, isTrue);
      expect(result.length, 2);
      expect(result.first.nameTransliteration, 'Al-Fatihah');
      expect(result.last.numberOfAyahs, 286);
    });

    test('harus mengembalikan list kosong jika repository mengembalikan list kosong', () async {
      fakeRepo.surahsToReturn = [];

      final result = await useCase();

      expect(fakeRepo.wasGetAllSurahsCalled, isTrue);
      expect(result, isEmpty);
    });
  });
}
