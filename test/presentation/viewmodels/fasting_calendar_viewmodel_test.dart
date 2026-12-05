// Test untuk FastingCalendarViewModel
// Menguji FastingType, FastingDayInfo, FastingCalendarState, dll

import 'package:flutter_test/flutter_test.dart';
import 'package:mengaji/presentation/viewmodels/fasting_calendar_viewmodel.dart';

void main() {
  group('FastingType Enum', () {
    test('harus memiliki semua tipe puasa yang diperlukan', () {
      expect(FastingType.values, contains(FastingType.seninKamis));
      expect(FastingType.values, contains(FastingType.ayyamulBidh));
      expect(FastingType.values, contains(FastingType.ramadhan));
      expect(FastingType.values, contains(FastingType.syawal));
      expect(FastingType.values, contains(FastingType.daud));
      expect(FastingType.values, contains(FastingType.arafah));
      expect(FastingType.values, contains(FastingType.asyura));
      expect(FastingType.values, contains(FastingType.tasua));
    });

    test('total jumlah tipe puasa harus 8', () {
      expect(FastingType.values.length, 8);
    });
  });

  group('FastingDayInfo', () {
    test('harus membuat instance dengan benar', () {
      final info = FastingDayInfo(
        date: DateTime(2025, 12, 14),
        types: const [FastingType.seninKamis],
      );

      expect(info.date.year, 2025);
      expect(info.types.first, FastingType.seninKamis);
    });

    test('hasAnyFasting harus true jika ada tipe puasa', () {
      final info = FastingDayInfo(
        date: DateTime(2025, 12, 14),
        types: const [FastingType.seninKamis],
      );

      expect(info.hasAnyFasting, isTrue);
    });

    test('hasAnyFasting harus false jika tidak ada tipe puasa', () {
      final info = FastingDayInfo(
        date: DateTime(2025, 12, 14),
        types: const [],
      );

      expect(info.hasAnyFasting, isFalse);
    });

    test('bisa memiliki multiple tipe puasa', () {
      final info = FastingDayInfo(
        date: DateTime(2025, 12, 14),
        types: const [FastingType.seninKamis, FastingType.ayyamulBidh],
      );

      expect(info.types.length, 2);
      expect(info.types, contains(FastingType.seninKamis));
      expect(info.types, contains(FastingType.ayyamulBidh));
    });
  });

  group('FastingCalendarState', () {
    test('harus membuat instance dengan benar', () {
      final month = DateTime(2025, 12);
      final selectedDate = DateTime(2025, 12, 14);

      final state = FastingCalendarState(
        visibleMonth: month,
        selectedDate: selectedDate,
      );

      expect(state.visibleMonth, month);
      expect(state.selectedDate, selectedDate);
    });

    test('copyWith harus menyalin dengan nilai baru', () {
      final month = DateTime(2025, 12);
      final selectedDate = DateTime(2025, 12, 14);
      final newMonth = DateTime(2026, 1);

      final state = FastingCalendarState(
        visibleMonth: month,
        selectedDate: selectedDate,
      );

      final newState = state.copyWith(visibleMonth: newMonth);

      expect(newState.visibleMonth, newMonth);
      expect(newState.selectedDate, selectedDate); // Tetap sama
    });

    test('copyWith tanpa parameter harus mengembalikan salinan identik', () {
      final month = DateTime(2025, 12);
      final selectedDate = DateTime(2025, 12, 14);

      final state = FastingCalendarState(
        visibleMonth: month,
        selectedDate: selectedDate,
      );

      final newState = state.copyWith();

      expect(newState.visibleMonth, state.visibleMonth);
      expect(newState.selectedDate, state.selectedDate);
    });
  });

  group('FastingCalendarNotifier', () {
    late FastingCalendarNotifier notifier;

    setUp(() {
      notifier = FastingCalendarNotifier();
    });

    test('state awal harus bulan dan tanggal hari ini', () {
      final now = DateTime.now();
      final state = notifier.state;

      expect(state.visibleMonth.year, now.year);
      expect(state.visibleMonth.month, now.month);
      expect(state.selectedDate.day, now.day);
    });

    test('goToPreviousMonth harus berpindah ke bulan sebelumnya', () {
      final initialMonth = notifier.state.visibleMonth.month;
      notifier.goToPreviousMonth();

      final expectedMonth = initialMonth == 1 ? 12 : initialMonth - 1;
      expect(notifier.state.visibleMonth.month, expectedMonth);
    });

    test('goToNextMonth harus berpindah ke bulan berikutnya', () {
      final initialMonth = notifier.state.visibleMonth.month;
      notifier.goToNextMonth();

      final expectedMonth = initialMonth == 12 ? 1 : initialMonth + 1;
      expect(notifier.state.visibleMonth.month, expectedMonth);
    });

    test('goToToday harus kembali ke hari ini', () {
      // Pindah ke bulan lain dulu
      notifier.goToNextMonth();
      notifier.goToNextMonth();

      // Kembali ke hari ini
      notifier.goToToday();

      final now = DateTime.now();
      expect(notifier.state.visibleMonth.month, now.month);
      expect(notifier.state.visibleMonth.year, now.year);
    });

    test('selectDate harus mengubah tanggal terpilih', () {
      final newDate = DateTime(2025, 12, 25);
      notifier.selectDate(newDate);

      expect(notifier.state.selectedDate, newDate);
    });

    test(
      'buildDaysInVisibleMonth harus mengembalikan semua hari dalam bulan',
      () {
        final days = notifier.buildDaysInVisibleMonth();

        // Minimal 28 hari, maksimal 31 hari
        expect(days.length, greaterThanOrEqualTo(28));
        expect(days.length, lessThanOrEqualTo(31));

        // Hari pertama harus tanggal 1
        expect(days.first.day, 1);

        // Semua hari harus di bulan yang sama
        for (final day in days) {
          expect(day.month, notifier.state.visibleMonth.month);
        }
      },
    );

    test('buildDayInfo harus mengembalikan FastingDayInfo', () {
      final date = DateTime.now();
      final info = notifier.buildDayInfo(date);

      expect(info, isA<FastingDayInfo>());
      expect(info.date, date);
      expect(info.types, isA<List<FastingType>>());
    });
  });
}
