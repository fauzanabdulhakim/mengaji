// Test untuk location_name_normalizer utility

import 'package:flutter_test/flutter_test.dart';
import 'package:mengaji/core/utils/location_name_normalizer.dart';

void main() {
  group('normalizeLocationName', () {
    test('harus menghapus prefix "Kota "', () {
      expect(normalizeLocationName('Kota Jakarta'), 'Jakarta');
      expect(normalizeLocationName('Kota Bandung'), 'Bandung');
      expect(normalizeLocationName('Kota Surabaya'), 'Surabaya');
    });

    test('harus menghapus prefix "kota " (lowercase)', () {
      expect(normalizeLocationName('kota Jakarta'), 'Jakarta');
      expect(normalizeLocationName('kota Bandung'), 'Bandung');
    });

    test('harus menghapus prefix "Kab. "', () {
      expect(normalizeLocationName('Kab. Bogor'), 'Bogor');
      expect(normalizeLocationName('Kab. Bekasi'), 'Bekasi');
    });

    test('harus menghapus prefix "kab. " (lowercase)', () {
      expect(normalizeLocationName('kab. Bogor'), 'Bogor');
      expect(normalizeLocationName('kab. Bekasi'), 'Bekasi');
    });

    test('harus trim whitespace', () {
      expect(normalizeLocationName('  Jakarta  '), 'Jakarta');
      expect(normalizeLocationName('  Kota Bandung  '), 'Bandung');
    });

    test('harus mengembalikan nama asli jika tidak ada prefix', () {
      expect(normalizeLocationName('Jakarta'), 'Jakarta');
      expect(normalizeLocationName('Bandung'), 'Bandung');
      expect(normalizeLocationName('SURABAYA'), 'SURABAYA');
    });

    test('harus menangani string kosong', () {
      expect(normalizeLocationName(''), '');
    });

    test(
      'harus tidak mengubah string jika hanya berisi prefix tanpa konten',
      () {
        // Ketika input seperti "Kota " (dengan trailing space),
        // trim() akan menghapus spasi sehingga jadi "Kota"
        // yang tidak match prefix "kota " (butuh spasi setelahnya)
        // Jadi hasilnya tetap "Kota"
        expect(normalizeLocationName('Kota '), 'Kota');
        expect(normalizeLocationName('Kab. '), 'Kab.');
      },
    );
  });
}
