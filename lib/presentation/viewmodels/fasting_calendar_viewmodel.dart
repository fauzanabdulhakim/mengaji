import 'package:flutter_riverpod/legacy.dart';
import 'package:hijri/hijri_calendar.dart';

/// Jenis-jenis puasa yang didukung kalender.
enum FastingType {
  seninKamis,
  ayyamulBidh,
  ramadhan,
  syawal,
  daud,
  arafah,
  asyura,
  tasua,
}

/// Informasi puasa untuk satu hari tertentu.
class FastingDayInfo {
  const FastingDayInfo({required this.date, required this.types});

  final DateTime date;
  final List<FastingType> types;

  bool get hasAnyFasting => types.isNotEmpty;
}

/// State kalender puasa yang ditampilkan di layar.
class FastingCalendarState {
  const FastingCalendarState({
    required this.visibleMonth,
    required this.selectedDate,
  });

  /// Bulan yang sedang ditampilkan (tanggal selalu di-set ke 1).
  final DateTime visibleMonth;

  /// Tanggal yang sedang dipilih pengguna.
  final DateTime selectedDate;

  FastingCalendarState copyWith({
    DateTime? visibleMonth,
    DateTime? selectedDate,
  }) {
    return FastingCalendarState(
      visibleMonth: visibleMonth ?? this.visibleMonth,
      selectedDate: selectedDate ?? this.selectedDate,
    );
  }
}

/// ViewModel untuk mengelola logika kalender puasa.
class FastingCalendarNotifier extends StateNotifier<FastingCalendarState> {
  FastingCalendarNotifier() : super(_initialState());

  static FastingCalendarState _initialState() {
    final DateTime now = DateTime.now();
    final DateTime month = DateTime(now.year, now.month);
    return FastingCalendarState(visibleMonth: month, selectedDate: now);
  }

  void goToPreviousMonth() {
    final DateTime current = state.visibleMonth;
    final DateTime prevMonth = DateTime(current.year, current.month - 1);
    state = state.copyWith(visibleMonth: prevMonth);
  }

  void goToNextMonth() {
    final DateTime current = state.visibleMonth;
    final DateTime nextMonth = DateTime(current.year, current.month + 1);
    state = state.copyWith(visibleMonth: nextMonth);
  }

  void goToToday() {
    final DateTime now = DateTime.now();
    final DateTime month = DateTime(now.year, now.month);
    state = state.copyWith(visibleMonth: month, selectedDate: now);
  }

  void selectDate(DateTime date) {
    state = state.copyWith(selectedDate: date);
  }

  /// Mengembalikan informasi puasa untuk tanggal tertentu.
  FastingDayInfo buildDayInfo(DateTime date) {
    return FastingDayInfo(date: date, types: _detectTypes(date));
  }

  /// Menghasilkan daftar semua tanggal dalam bulan yang sedang ditampilkan.
  List<DateTime> buildDaysInVisibleMonth() {
    final DateTime month = state.visibleMonth;
    final DateTime nextMonth = DateTime(month.year, month.month + 1, 1);
    final DateTime last = nextMonth.subtract(const Duration(days: 1));
    final int totalDays = last.day;
    return List<DateTime>.generate(
      totalDays,
      (int index) => DateTime(month.year, month.month, index + 1),
    );
  }

  List<FastingType> _detectTypes(DateTime date) {
    final List<FastingType> types = <FastingType>[];

    // Konversi ke tanggal Hijriah untuk menentukan jenis puasa berbasis kalender Hijriah.
    final HijriCalendar hDate = HijriCalendar.fromDate(date);
    final int hMonth = hDate
        .hMonth; // 1 = Muharram, 9 = Ramadhan, 10 = Syawal, 12 = Dzulhijjah
    final int hDay = hDate.hDay;

    // Hari-hari yang diharamkan puasa: 1 Syawal, 10-13 Dzulhijjah.
    final bool isEidOrTashriq =
        (hMonth == 10 && hDay == 1) || // Idul Fitri
        (hMonth == 12 &&
            (hDay == 10 ||
                (hDay >= 11 && hDay <= 13))); // Idul Adha & hari tasyrik

    // Ramadhan (bulan 9 Hijriah) - puasa wajib.
    if (hMonth == 9) {
      types.add(FastingType.ramadhan);
    }

    // Bulan Syawal (10 Hijriah) - puasa Syawal 6 hari (di luar Idul Fitri).
    if (hMonth == 10 && hDay != 1) {
      types.add(FastingType.syawal);
    }

    // Puasa Ayyamul Bidh (13-15 setiap bulan Hijriah), kecuali hari yang diharamkan puasa.
    if (!isEidOrTashriq && hDay >= 13 && hDay <= 15) {
      types.add(FastingType.ayyamulBidh);
    }

    // Puasa Arafah (9 Dzulhijjah).
    if (hMonth == 12 && hDay == 9) {
      types.add(FastingType.arafah);
    }

    // Puasa Asyura (10 Muharram) dan Tasu'a (9 Muharram).
    if (hMonth == 1 && hDay == 9) {
      types.add(FastingType.tasua);
    }
    if (hMonth == 1 && hDay == 10) {
      types.add(FastingType.asyura);
    }

    // Puasa Senin-Kamis (Senin=1, Kamis=4), di luar hari yang diharamkan puasa.
    if (!isEidOrTashriq &&
        (date.weekday == DateTime.monday ||
            date.weekday == DateTime.thursday)) {
      types.add(FastingType.seninKamis);
    }

    // Puasa Daud: pola selang-seling. Di sini ditandai untuk hari ganjil Hijriah
    // di luar Ramadhan dan hari raya/tasyrik, sebagai panduan umum.
    if (!isEidOrTashriq && hMonth != 9 && hDay.isOdd) {
      types.add(FastingType.daud);
    }

    return types;
  }
}

/// Provider global untuk state kalender puasa.
final fastingCalendarProvider =
    StateNotifierProvider<FastingCalendarNotifier, FastingCalendarState>(
      (ref) => FastingCalendarNotifier(),
    );
