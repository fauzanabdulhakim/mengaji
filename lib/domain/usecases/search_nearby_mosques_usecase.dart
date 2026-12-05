import 'package:mengaji/data/repositories/mosque_repository.dart';
import 'package:mengaji/domain/entities/mosque.dart';

/// UseCase untuk mencari daftar masjid dan tempat ibadah di sekitar koordinat tertentu.
class SearchNearbyMosquesUseCase {
  final MosqueRepository _repository;

  const SearchNearbyMosquesUseCase(this._repository);

  /// Menjalankan pencarian masjid di sekitar koordinat [lat] dan [lng] dengan [radius] dalam meter (default 3000m).
  Future<List<Mosque>> call({
    required double lat,
    required double lng,
    int radius = 3000,
  }) async {
    return _repository.getNearbyMosques(
      lat: lat,
      lng: lng,
      radius: radius,
    );
  }
}
