import 'package:equatable/equatable.dart';

/// Representasi lokasi/kota jadwal sholat dari API MyQuran.
class PrayerLocation extends Equatable {
  final String id;
  final String name;

  const PrayerLocation({required this.id, required this.name});

  @override
  List<Object?> get props => [id, name];
}

/// Jadwal sholat harian untuk satu lokasi tertentu.
class PrayerTimes extends Equatable {
  final String cityId;
  final String cityName;
  final DateTime date;

  final DateTime imsak;
  final DateTime subuh;
  final DateTime terbit;
  final DateTime dhuha;
  final DateTime dzuhur;
  final DateTime ashar;
  final DateTime maghrib;
  final DateTime isya;

  const PrayerTimes({
    required this.cityId,
    required this.cityName,
    required this.date,
    required this.imsak,
    required this.subuh,
    required this.terbit,
    required this.dhuha,
    required this.dzuhur,
    required this.ashar,
    required this.maghrib,
    required this.isya,
  });

  @override
  List<Object?> get props => [
    cityId,
    cityName,
    date,
    imsak,
    subuh,
    terbit,
    dhuha,
    dzuhur,
    ashar,
    maghrib,
    isya,
  ];
}
