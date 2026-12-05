import 'package:flutter_test/flutter_test.dart';
import 'package:mengaji/domain/repositories/quran_repository.dart';
import 'package:mengaji/domain/usecases/toggle_bookmark_usecase.dart';

class FakeQuranRepository implements QuranRepository {
  int? capturedSurahNumber;
  int? capturedAyahNumber;
  bool wasToggleBookmarkCalled = false;

  @override
  Future<void> toggleBookmark(int surahNumber, int ayahNumber) async {
    wasToggleBookmarkCalled = true;
    capturedSurahNumber = surahNumber;
    capturedAyahNumber = ayahNumber;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('ToggleBookmarkUseCase Unit Test', () {
    late FakeQuranRepository fakeRepo;
    late ToggleBookmarkUseCase useCase;

    setUp(() {
      fakeRepo = FakeQuranRepository();
      useCase = ToggleBookmarkUseCase(fakeRepo);
    });

    test('harus meneruskan nomor surah dan ayat ke repository.toggleBookmark', () async {
      await useCase(surahNumber: 2, ayahNumber: 255);

      expect(fakeRepo.wasToggleBookmarkCalled, isTrue);
      expect(fakeRepo.capturedSurahNumber, 2);
      expect(fakeRepo.capturedAyahNumber, 255);
    });
  });
}
