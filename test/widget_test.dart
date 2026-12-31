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

  test('prayer times are local, with Cairo Dhuhr near 10:00 UTC', () {
    const cairo = PrayerLocation(city: 'القاهرة، مصر', latitude: 30.0444, longitude: 31.2357);
    final dhuhr = PrayerCalculator.forDate(cairo, DateTime(2026, 12, 31))[2].time;

    expect(dhuhr.isUtc, isFalse);
    expect(dhuhr.toUtc().hour, anyOf(9, 10));
  });

  testWidgets('loads all bundled Azkar categories', (tester) async {
    final categories = (await tester.runAsync(loadAzkar))!;

    expect(categories.length, 133);
    expect(categories.every((c) => c.items.isNotEmpty), isTrue);
  });
}
