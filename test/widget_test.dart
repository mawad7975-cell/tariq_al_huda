import 'package:flutter_test/flutter_test.dart';
import 'package:tariq_al_huda/core/services/prayer_calculator.dart';
import 'package:tariq_al_huda/features/azkar/azkar_data.dart';
import 'package:tariq_al_huda/features/library/hadith_book_names.dart';
import 'package:tariq_al_huda/features/worship/worship_data.dart';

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

  testWidgets('loads all bundled Azkar categories and groups them', (tester) async {
    final categories = (await tester.runAsync(loadAzkar))!;

    expect(categories.length, 133);
    expect(categories.every((c) => c.items.isNotEmpty), isTrue);

    final azkarOnly = categories.where((c) => !isPureDuaCategory(c.title)).toList();
    final duasOnly = categories.where((c) => isPureDuaCategory(c.title)).toList();
    final azkarGroups = groupAzkarCategories(azkarOnly, duas: false);
    final duaGroups = groupAzkarCategories(duasOnly, duas: true);

    expect(azkarOnly.length + duasOnly.length, 133);
    expect(azkarGroups.every((g) => g.id.startsWith('azkar_')), isTrue);
    expect(duaGroups.every((g) => g.id.startsWith('duas_')), isTrue);
    expect(azkarGroups.fold<int>(0, (s, g) => s + g.categories.length), azkarOnly.length);
    expect(duaGroups.fold<int>(0, (s, g) => s + g.categories.length), duasOnly.length);
  });

  test('maps Bukhari and Muslim book numbers to Arabic titles', () {
    expect(hadithBookTitle('bukhari', 1), 'كتاب بدء الوحي');
    expect(hadithBookTitle('bukhari', 2), 'كتاب الإيمان');
    expect(hadithBookTitle('muslim', 1), 'كتاب الإيمان');
  });

  testWidgets('loads and verifies offline worship assets for Wudu and Prayer', (tester) async {
    final wudu = (await tester.runAsync(loadWuduGuide))!;
    final prayer = (await tester.runAsync(loadPrayerGuide))!;
    final verified = (await tester.runAsync(verifyWorshipAssets))!;

    expect(wudu.steps.length, 8);
    expect(prayer.steps.length, 9);
    expect(prayer.rakahs.length, 5);
    expect(prayer.pillars, isNotEmpty);
    expect(verified, isTrue);
  });
}
