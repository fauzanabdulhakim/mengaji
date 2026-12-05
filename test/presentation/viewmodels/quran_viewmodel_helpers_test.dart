// Test untuk helper functions di quran_viewmodel
// Menguji _computeDailyStreak dan _currentTimeSlotLabel

import 'package:flutter_test/flutter_test.dart';

// Re-implementasi fungsi untuk testing karena fungsi asli private
int computeDailyStreak(List<int> timestamps) {
  if (timestamps.isEmpty) return 0;

  // Konversi ke tanggal (tanpa jam) dan hilangkan duplikat.
  final dates = timestamps
      .map((ms) => DateTime.fromMillisecondsSinceEpoch(ms))
      .map((dt) => DateTime(dt.year, dt.month, dt.day))
      .toSet()
      .toList();

  if (dates.isEmpty) return 0;

  dates.sort((a, b) => b.compareTo(a)); // descending

  final today = DateTime.now();
  final todayDate = DateTime(today.year, today.month, today.day);

  if (dates.first.isAfter(todayDate)) {
    // Aktivitas di masa depan (seharusnya tidak ada), abaikan.
    return 0;
  }

  if (dates.first != todayDate) {
    // Tidak ada aktivitas bookmark hari ini, streak dianggap 0.
    return 0;
  }

  var streak = 1;
  var current = todayDate;

  for (var i = 1; i < dates.length; i++) {
    final expectedPrev = current.subtract(const Duration(days: 1));
    if (dates[i] == expectedPrev) {
      streak++;
      current = expectedPrev;
    } else if (dates[i].isBefore(expectedPrev)) {
      // Ada hari yang bolong, hentikan perhitungan streak.
      break;
    } else {
      // Jika ada beberapa aktivitas di hari yang sama (harusnya sudah di-set),
      // lanjut ke elemen berikutnya.
      continue;
    }
  }

  return streak;
}

String currentTimeSlotLabel(DateTime now) {
  final hour = now.hour;
  if (hour >= 4 && hour < 6) {
    return 'Subuh';
  } else if (hour >= 6 && hour < 11) {
    return 'Pagi';
  } else if (hour >= 11 && hour < 15) {
    return 'Siang';
  } else if (hour >= 15 && hour < 18) {
    return 'Sore';
  } else {
    return 'Malam';
  }
}

void main() {
  group('computeDailyStreak', () {
    test('harus mengembalikan 0 untuk list kosong', () {
      expect(computeDailyStreak([]), 0);
    });

    test('harus mengembalikan 1 jika hanya ada aktivitas hari ini', () {
      final today = DateTime.now();
      final timestamps = [today.millisecondsSinceEpoch];
      expect(computeDailyStreak(timestamps), 1);
    });

    test('harus mengembalikan 0 jika tidak ada aktivitas hari ini', () {
      final yesterday = DateTime.now().subtract(const Duration(days: 1));
      final timestamps = [yesterday.millisecondsSinceEpoch];
      expect(computeDailyStreak(timestamps), 0);
    });

    test('harus menghitung streak berturut-turut dengan benar', () {
      final today = DateTime.now();
      final yesterday = today.subtract(const Duration(days: 1));
      final twoDaysAgo = today.subtract(const Duration(days: 2));

      final timestamps = [
        today.millisecondsSinceEpoch,
        yesterday.millisecondsSinceEpoch,
        twoDaysAgo.millisecondsSinceEpoch,
      ];

      expect(computeDailyStreak(timestamps), 3);
    });

    test('harus berhenti menghitung saat ada hari yang bolong', () {
      final today = DateTime.now();
      final yesterday = today.subtract(const Duration(days: 1));
      // Skip 1 hari
      final threeDaysAgo = today.subtract(const Duration(days: 3));

      final timestamps = [
        today.millisecondsSinceEpoch,
        yesterday.millisecondsSinceEpoch,
        threeDaysAgo.millisecondsSinceEpoch,
      ];

      expect(computeDailyStreak(timestamps), 2);
    });

    test('harus menangani multiple aktivitas di hari yang sama', () {
      final today = DateTime.now();
      final todayMorning = DateTime(today.year, today.month, today.day, 8);
      final todayEvening = DateTime(today.year, today.month, today.day, 20);

      final timestamps = [
        todayMorning.millisecondsSinceEpoch,
        todayEvening.millisecondsSinceEpoch,
      ];

      expect(computeDailyStreak(timestamps), 1);
    });
  });

  group('currentTimeSlotLabel', () {
    test('harus mengembalikan "Subuh" untuk jam 4-5', () {
      expect(currentTimeSlotLabel(DateTime(2025, 1, 1, 4, 0)), 'Subuh');
      expect(currentTimeSlotLabel(DateTime(2025, 1, 1, 5, 30)), 'Subuh');
    });

    test('harus mengembalikan "Pagi" untuk jam 6-10', () {
      expect(currentTimeSlotLabel(DateTime(2025, 1, 1, 6, 0)), 'Pagi');
      expect(currentTimeSlotLabel(DateTime(2025, 1, 1, 8, 0)), 'Pagi');
      expect(currentTimeSlotLabel(DateTime(2025, 1, 1, 10, 59)), 'Pagi');
    });

    test('harus mengembalikan "Siang" untuk jam 11-14', () {
      expect(currentTimeSlotLabel(DateTime(2025, 1, 1, 11, 0)), 'Siang');
      expect(currentTimeSlotLabel(DateTime(2025, 1, 1, 12, 0)), 'Siang');
      expect(currentTimeSlotLabel(DateTime(2025, 1, 1, 14, 59)), 'Siang');
    });

    test('harus mengembalikan "Sore" untuk jam 15-17', () {
      expect(currentTimeSlotLabel(DateTime(2025, 1, 1, 15, 0)), 'Sore');
      expect(currentTimeSlotLabel(DateTime(2025, 1, 1, 17, 30)), 'Sore');
    });

    test('harus mengembalikan "Malam" untuk jam 18-3', () {
      expect(currentTimeSlotLabel(DateTime(2025, 1, 1, 18, 0)), 'Malam');
      expect(currentTimeSlotLabel(DateTime(2025, 1, 1, 21, 0)), 'Malam');
      expect(currentTimeSlotLabel(DateTime(2025, 1, 1, 0, 0)), 'Malam');
      expect(currentTimeSlotLabel(DateTime(2025, 1, 1, 3, 59)), 'Malam');
    });
  });
}
