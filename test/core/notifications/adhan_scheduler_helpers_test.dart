// Test untuk AdhanSchedulerService helper function
// Menguji _isSameDate dan _shouldPlayFullAdhan logic

import 'package:flutter_test/flutter_test.dart';

// Re-implementasi fungsi untuk testing karena fungsi asli private
bool isSameDate(DateTime a, DateTime b) {
  return a.year == b.year && a.month == b.month && a.day == b.day;
}

bool shouldPlayFullAdhan(String id) {
  const fullAdhanTimes = <String>{
    'subuh',
    'dzuhur',
    'ashar',
    'maghrib',
    'isya',
  };
  return fullAdhanTimes.contains(id.toLowerCase());
}

void main() {
  group('isSameDate', () {
    test('harus mengembalikan true untuk tanggal yang sama', () {
      final date1 = DateTime(2025, 12, 14, 10, 30);
      final date2 = DateTime(2025, 12, 14, 15, 45);

      expect(isSameDate(date1, date2), isTrue);
    });

    test('harus mengembalikan false untuk hari berbeda', () {
      final date1 = DateTime(2025, 12, 14);
      final date2 = DateTime(2025, 12, 15);

      expect(isSameDate(date1, date2), isFalse);
    });

    test('harus mengembalikan false untuk bulan berbeda', () {
      final date1 = DateTime(2025, 12, 14);
      final date2 = DateTime(2025, 11, 14);

      expect(isSameDate(date1, date2), isFalse);
    });

    test('harus mengembalikan false untuk tahun berbeda', () {
      final date1 = DateTime(2025, 12, 14);
      final date2 = DateTime(2024, 12, 14);

      expect(isSameDate(date1, date2), isFalse);
    });

    test('harus mengabaikan perbedaan jam', () {
      final date1 = DateTime(2025, 12, 14, 0, 0, 0);
      final date2 = DateTime(2025, 12, 14, 23, 59, 59);

      expect(isSameDate(date1, date2), isTrue);
    });
  });

  group('shouldPlayFullAdhan', () {
    test('harus mengembalikan true untuk waktu sholat wajib', () {
      expect(shouldPlayFullAdhan('subuh'), isTrue);
      expect(shouldPlayFullAdhan('dzuhur'), isTrue);
      expect(shouldPlayFullAdhan('ashar'), isTrue);
      expect(shouldPlayFullAdhan('maghrib'), isTrue);
      expect(shouldPlayFullAdhan('isya'), isTrue);
    });

    test('harus mengembalikan false untuk waktu bukan sholat wajib', () {
      expect(shouldPlayFullAdhan('imsak'), isFalse);
      expect(shouldPlayFullAdhan('terbit'), isFalse);
      expect(shouldPlayFullAdhan('dhuha'), isFalse);
    });

    test('harus case-insensitive', () {
      expect(shouldPlayFullAdhan('SUBUH'), isTrue);
      expect(shouldPlayFullAdhan('Dzuhur'), isTrue);
      expect(shouldPlayFullAdhan('ASHAR'), isTrue);
      expect(shouldPlayFullAdhan('Maghrib'), isTrue);
      expect(shouldPlayFullAdhan('ISYA'), isTrue);
    });

    test('harus mengembalikan false untuk string yang tidak dikenal', () {
      expect(shouldPlayFullAdhan('unknown'), isFalse);
      expect(shouldPlayFullAdhan(''), isFalse);
      expect(shouldPlayFullAdhan('random'), isFalse);
    });
  });
}
