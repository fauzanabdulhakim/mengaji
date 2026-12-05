import 'package:mengaji/domain/repositories/quran_repository.dart';

/// UseCase untuk menambah atau menghapus penanda bookmark pada suatu ayat.
class ToggleBookmarkUseCase {
  final QuranRepository _repository;

  const ToggleBookmarkUseCase(this._repository);

  /// Eksekusi toggle bookmark ayat Al-Quran.
  Future<void> call({
    required int surahNumber,
    required int ayahNumber,
  }) async {
    return _repository.toggleBookmark(surahNumber, ayahNumber);
  }
}
