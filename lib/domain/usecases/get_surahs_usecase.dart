import 'package:mengaji/domain/entities/quran.dart';
import 'package:mengaji/domain/repositories/quran_repository.dart';

/// UseCase untuk mengambil seluruh daftar 114 Surah Al-Quran.
class GetSurahsUseCase {
  final QuranRepository _repository;

  const GetSurahsUseCase(this._repository);

  /// Eksekusi pengambilan daftar surah.
  Future<List<Surah>> call() async {
    return _repository.getAllSurahs();
  }
}
