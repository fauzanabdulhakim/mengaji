import 'package:flutter_test/flutter_test.dart';
import 'package:mengaji/data/repositories/mosque_repository.dart';
import 'package:mengaji/domain/entities/mosque.dart';
import 'package:mengaji/domain/usecases/search_nearby_mosques_usecase.dart';

class FakeMosqueRepository extends MosqueRepository {
  double? lastLat;
  double? lastLng;
  int? lastRadius;

  final List<Mosque> sampleMosques = [
    const Mosque(
      id: '1',
      name: 'Masjid Agung',
      lat: -6.2088,
      lng: 106.8456,
      type: 'Masjid',
      distance: 120,
    ),
  ];

  @override
  Future<List<Mosque>> getNearbyMosques({
    required double lat,
    required double lng,
    int radius = 3000,
  }) async {
    lastLat = lat;
    lastLng = lng;
    lastRadius = radius;
    return sampleMosques;
  }
}

void main() {
  group('SearchNearbyMosquesUseCase Unit Tests', () {
    late FakeMosqueRepository fakeRepository;
    late SearchNearbyMosquesUseCase useCase;

    setUp(() {
      fakeRepository = FakeMosqueRepository();
      useCase = SearchNearbyMosquesUseCase(fakeRepository);
    });

    test('harus mendelegasikan pemanggilan getNearbyMosques dengan parameter yang benar', () async {
      const lat = -6.2000;
      const lng = 106.8000;
      const radius = 2500;

      final result = await useCase(lat: lat, lng: lng, radius: radius);

      expect(result.length, equals(1));
      expect(result.first.name, equals('Masjid Agung'));
      expect(fakeRepository.lastLat, equals(lat));
      expect(fakeRepository.lastLng, equals(lng));
      expect(fakeRepository.lastRadius, equals(radius));
    });

    test('harus menggunakan default radius 3000 jika radius tidak disediakan', () async {
      await useCase(lat: -6.1, lng: 106.7);

      expect(fakeRepository.lastRadius, equals(3000));
    });
  });
}
