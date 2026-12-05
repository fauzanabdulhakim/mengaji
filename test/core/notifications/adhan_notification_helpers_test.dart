// Test untuk AdhanNotificationService helper functions
// Menguji _buildNotificationId dan _labelForId logic

import 'package:flutter_test/flutter_test.dart';

// Re-implementasi fungsi untuk testing karena fungsi asli private
int buildNotificationId(DateTime date, String prayerId) {
  final base = date.year * 10000 + date.month * 100 + date.day;
  final offset = switch (prayerId) {
    'imsak' => 1,
    'subuh' => 2,
    'terbit' => 3,
    'dhuha' => 4,
    'dzuhur' => 5,
    'ashar' => 6,
    'maghrib' => 7,
    'isya' => 8,
    _ => 99,
  };
  return base * 10 + offset;
}

String labelForId(String id) {
  switch (id) {
    case 'imsak':
      return 'Imsak';
    case 'subuh':
      return 'Subuh';
    case 'terbit':
      return 'Terbit';
    case 'dhuha':
      return 'Dhuha';
    case 'dzuhur':
      return 'Dzuhur';
    case 'ashar':
      return 'Ashar';
    case 'maghrib':
      return 'Maghrib';
    case 'isya':
      return 'Isya';
    default:
      return id;
  }
}

void main() {
  group('buildNotificationId', () {
    test('harus menghasilkan ID unik untuk setiap waktu sholat', () {
      final date = DateTime(2025, 12, 14);

      final imsakId = buildNotificationId(date, 'imsak');
      final subuhId = buildNotificationId(date, 'subuh');
      final terbitId = buildNotificationId(date, 'terbit');
      final dhuhaId = buildNotificationId(date, 'dhuha');
      final dzuhurId = buildNotificationId(date, 'dzuhur');
      final asharId = buildNotificationId(date, 'ashar');
      final maghribId = buildNotificationId(date, 'maghrib');
      final isyaId = buildNotificationId(date, 'isya');

      // Semua ID harus berbeda
      final allIds = {
        imsakId,
        subuhId,
        terbitId,
        dhuhaId,
        dzuhurId,
        asharId,
        maghribId,
        isyaId,
      };
      expect(allIds.length, 8);
    });

    test('harus menghasilkan ID berbeda untuk tanggal berbeda', () {
      final date1 = DateTime(2025, 12, 14);
      final date2 = DateTime(2025, 12, 15);

      final id1 = buildNotificationId(date1, 'subuh');
      final id2 = buildNotificationId(date2, 'subuh');

      expect(id1, isNot(equals(id2)));
    });

    test('harus konsisten untuk input yang sama', () {
      final date = DateTime(2025, 12, 14);

      final id1 = buildNotificationId(date, 'maghrib');
      final id2 = buildNotificationId(date, 'maghrib');

      expect(id1, equals(id2));
    });

    test('harus menggunakan offset 99 untuk ID yang tidak dikenal', () {
      final date = DateTime(2025, 12, 14);

      final unknownId = buildNotificationId(date, 'unknown');
      // Base = 20251214, ID = 20251214 * 10 + 99 = 202512239
      // Karena 99 > 10, hasil % 10 tidak bisa mengeceknya secara langsung
      // Cukup pastikan ID berbeda dari ID valid
      final validIds = [
        buildNotificationId(date, 'imsak'),
        buildNotificationId(date, 'subuh'),
        buildNotificationId(date, 'terbit'),
        buildNotificationId(date, 'dhuha'),
        buildNotificationId(date, 'dzuhur'),
        buildNotificationId(date, 'ashar'),
        buildNotificationId(date, 'maghrib'),
        buildNotificationId(date, 'isya'),
      ];
      expect(validIds, isNot(contains(unknownId)));
    });

    test('format ID harus benar: YYYYMMDD*10 + offset', () {
      final date = DateTime(2025, 12, 14);

      final imsakId = buildNotificationId(date, 'imsak');
      // Base = 2025 * 10000 + 12 * 100 + 14 = 20251214
      // ID = 20251214 * 10 + 1 = 202512141
      expect(imsakId, 202512141);

      final isyaId = buildNotificationId(date, 'isya');
      // ID = 20251214 * 10 + 8 = 202512148
      expect(isyaId, 202512148);
    });
  });

  group('labelForId', () {
    test('harus mengembalikan label yang benar untuk setiap ID', () {
      expect(labelForId('imsak'), 'Imsak');
      expect(labelForId('subuh'), 'Subuh');
      expect(labelForId('terbit'), 'Terbit');
      expect(labelForId('dhuha'), 'Dhuha');
      expect(labelForId('dzuhur'), 'Dzuhur');
      expect(labelForId('ashar'), 'Ashar');
      expect(labelForId('maghrib'), 'Maghrib');
      expect(labelForId('isya'), 'Isya');
    });

    test('harus mengembalikan ID asli untuk ID yang tidak dikenal', () {
      expect(labelForId('unknown'), 'unknown');
      expect(labelForId('test'), 'test');
      expect(labelForId(''), '');
    });

    test('label harus memiliki huruf kapital di awal', () {
      final labels = [
        labelForId('imsak'),
        labelForId('subuh'),
        labelForId('terbit'),
        labelForId('dhuha'),
        labelForId('dzuhur'),
        labelForId('ashar'),
        labelForId('maghrib'),
        labelForId('isya'),
      ];

      for (final label in labels) {
        expect(label[0], label[0].toUpperCase());
      }
    });
  });
}
