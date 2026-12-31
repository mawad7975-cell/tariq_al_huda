import 'dart:math' as math;

import 'package:adhan_dart/adhan_dart.dart';

class PrayerLocation {
  final String city;
  final double latitude;
  final double longitude;

  const PrayerLocation({
    required this.city,
    required this.latitude,
    required this.longitude,
  });
}

class PrayerTimeEntry {
  final String id;
  final String name;
  final DateTime time;
  final bool hasAdhan;

  const PrayerTimeEntry({
    required this.id,
    required this.name,
    required this.time,
    this.hasAdhan = true,
  });
}

class PrayerCalculator {
  const PrayerCalculator._();

  static List<PrayerTimeEntry> forDate(PrayerLocation location, DateTime date) {
    final params = CalculationMethodParameters.egyptian();
    params.madhab = Madhab.shafi;
    final result = PrayerTimes(
      coordinates: Coordinates(location.latitude, location.longitude),
      date: DateTime(date.year, date.month, date.day),
      calculationParameters: params,
    );
    return [
      PrayerTimeEntry(id: 'fajr', name: 'الفجر', time: result.fajr.toLocal()),
      PrayerTimeEntry(id: 'sunrise', name: 'الشروق', time: result.sunrise.toLocal(), hasAdhan: false),
      PrayerTimeEntry(id: 'dhuhr', name: 'الظهر', time: result.dhuhr.toLocal()),
      PrayerTimeEntry(id: 'asr', name: 'العصر', time: result.asr.toLocal()),
      PrayerTimeEntry(id: 'maghrib', name: 'المغرب', time: result.maghrib.toLocal()),
      PrayerTimeEntry(id: 'isha', name: 'العشاء', time: result.isha.toLocal()),
    ];
  }

  static double qiblaBearing(double latitude, double longitude) {
    const kaabaLatitude = 21.422487;
    const kaabaLongitude = 39.826206;
    final lat = _rad(latitude);
    final delta = _rad(kaabaLongitude - longitude);
    final bearing = math.atan2(
      math.sin(delta),
      math.cos(lat) * math.tan(_rad(kaabaLatitude)) - math.sin(lat) * math.cos(delta),
    );
    return (bearing * 180 / math.pi + 360) % 360;
  }

  static String gregorianDate(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';

  /// Tabular Islamic civil calendar (a display approximation; local authorities may differ by a day).
  static String hijriDate(DateTime date) {
    const epoch = 1948440;
    final jd = _gregorianJulianDay(date.year, date.month, date.day);
    var l = jd - epoch + 10632;
    final n = ((l - 1) / 10631).floor();
    l = l - 10631 * n + 354;
    final j = ((10985 - l) / 5316).floor() * ((50 * l / 17719).floor()) +
        (l / 5670).floor() * ((43 * l / 15238).floor());
    l = l - ((30 - j) / 15).floor() * ((17719 * j / 50).floor()) -
        (j / 16).floor() * ((15238 * j / 43).floor()) + 29;
    final month = math.min(12, (24 * l / 709).floor());
    final day = l - (709 * month / 24).floor();
    final year = 30 * n + j - 30;
    const months = [
      'محرم', 'صفر', 'ربيع الأول', 'ربيع الآخر', 'جمادى الأولى', 'جمادى الآخرة',
      'رجب', 'شعبان', 'رمضان', 'شوال', 'ذو القعدة', 'ذو الحجة',
    ];
    if (month < 1 || month > 12 || year < 1) return 'التاريخ الهجري';
    return '$day ${months[month - 1]} $year هـ';
  }

  static int _gregorianJulianDay(int year, int month, int day) {
    final a = ((14 - month) / 12).floor();
    final y = year + 4800 - a;
    final m = month + 12 * a - 3;
    return day + ((153 * m + 2) / 5).floor() + 365 * y + (y / 4).floor() -
        (y / 100).floor() + (y / 400).floor() - 32045;
  }

  static double _rad(double degrees) => degrees * math.pi / 180;
}
