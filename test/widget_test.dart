import 'package:flutter_test/flutter_test.dart';
import 'package:tariq_al_huda/core/services/prayer_calculator.dart';
import 'package:tariq_al_huda/features/azkar/azkar_data.dart';

void main() {
  test('calculates six prayer-time rows locally for a selected location', () {
    const cairo = PrayerLocation(city: 'القاهرة، مصر', latitude: 30.0444, longitude: 31.2357);
    final entries = PrayerCalculator.forDate(cairo, DateTime(2026, 12, 31));

    expect(entries, hasLength(6));
    expect(entries.map((entry) => entry.id), ['fajr', 'sunrise', 'dhuhr', 'asr', 'maghrib', 'isha']);
    expect(entries.where((entry) => entry.hasAdhan).length, 5);
    expect(entries.every((entry) => entry.time.year == 2026), isTrue);
  });

  test('calculates a normalized Qibla bearing and a Hijri date label', () {
    final bearing = PrayerCalculator.qiblaBearing(30.0444, 31.2357);

    expect(bearing, inInclusiveRange(0, 360));
    expect(PrayerCalculator.hijriDate(DateTime(2026, 12, 31)), contains('هـ'));
  });

  test('provides all requested Azkar categories with readable text', () {
    expect(azkarCategories.map((category) => category.title), [
      'أذكار الصباح',
      'أذكار المساء',
      'أذكار بعد الصلاة',
      'أدعية قرآنية',
    ]);
    expect(azkarCategories.every((category) => category.items.isNotEmpty), isTrue);
    expect(azkarCategories.expand((category) => category.items).every((item) => item.text.isNotEmpty), isTrue);
  });
}
