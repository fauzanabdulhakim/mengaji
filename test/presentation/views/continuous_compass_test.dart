// Unit test untuk logika shortest path rotasi kompas

import 'package:flutter_test/flutter_test.dart';

double computeShortestPathDiff(double newAngle, double previousAngle) {
  double diff = newAngle - previousAngle;
  if (diff > 180) {
    diff -= 360;
  } else if (diff < -180) {
    diff += 360;
  }
  return diff;
}

void main() {
  group('Continuous Compass Rotation Logic', () {
    test('berputar searah jarum jam melewati 0 derajat (359 ke 1) menghasilkan selisih +2', () {
      final diff = computeShortestPathDiff(1.0, 359.0);
      expect(diff, equals(2.0));
    });

    test('berputar berlawanan jarum jam melewati 0 derajat (1 ke 359) menghasilkan selisih -2', () {
      final diff = computeShortestPathDiff(359.0, 1.0);
      expect(diff, equals(-2.0));
    });

    test('perubahan sudut normal (45 ke 90) menghasilkan selisih +45', () {
      final diff = computeShortestPathDiff(90.0, 45.0);
      expect(diff, equals(45.0));
    });

    test('perubahan sudut normal (90 ke 45) menghasilkan selisih -45', () {
      final diff = computeShortestPathDiff(45.0, 90.0);
      expect(diff, equals(-45.0));
    });
  });
}
