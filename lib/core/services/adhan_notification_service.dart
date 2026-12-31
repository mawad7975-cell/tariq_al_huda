import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'prayer_calculator.dart';

class AdhanSound {
  final String id;
  final String name;
  final String resource;

  const AdhanSound(this.id, this.name, this.resource);

  static const options = <AdhanSound>[
    AdhanSound('cc0_beautiful', 'أذان 1 — CC0', 'adhan_cc0_beautiful'),
    AdhanSound('cc_by_sa', 'أذان 2 — CC BY-SA', 'adhan_cc_by_sa'),
    AdhanSound('cc0_short', 'أذان 3 — CC0', 'adhan_cc0_short'),
  ];
}

class AdhanNotificationService {
  AdhanNotificationService._();
  static final AdhanNotificationService instance = AdhanNotificationService._();

  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  Future<void> initialize() async {
    if (_initialized) return;
    tzdata.initializeTimeZones();
    try {
      final zone = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(zone.identifier));
    } catch (_) {
      // The default tz database location is retained if the device does not expose an IANA ID.
    }
    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    );
    await _plugin.initialize(settings);
    final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    for (final sound in AdhanSound.options) {
      await android?.createNotificationChannel(AndroidNotificationChannel(
        'adhan_${sound.id}',
        'الأذان — ${sound.name}',
        description: 'تنبيهات مواقيت الصلاة',
        importance: Importance.max,
        playSound: true,
        sound: RawResourceAndroidNotificationSound(sound.resource),
      ));
    }
    _initialized = true;
  }

  Future<bool> requestAndroidPermissions() async {
    await initialize();
    final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    final notificationGranted = await android?.requestNotificationsPermission() ?? true;
    final exactGranted = await android?.requestExactAlarmsPermission() ?? false;
    return notificationGranted && exactGranted;
  }

  Future<String> selectedSoundId() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString('adhan_sound_id');
    return AdhanSound.options.any((sound) => sound.id == saved)
        ? saved!
        : AdhanSound.options.first.id;
  }

  Future<void> setSoundId(String id) async {
    if (!AdhanSound.options.any((sound) => sound.id == id)) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('adhan_sound_id', id);
  }

  Future<void> schedule(PrayerLocation location) async {
    await initialize();
    final prefs = await SharedPreferences.getInstance();
    final selectedId = prefs.getString('adhan_sound_id') ?? AdhanSound.options.first.id;
    final sound = AdhanSound.options.firstWhere(
      (item) => item.id == selectedId,
      orElse: () => AdhanSound.options.first,
    );
    final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    final canExact = await android?.canScheduleExactNotifications() ?? false;
    final mode = canExact
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;

    await _plugin.cancelAll();
    final now = DateTime.now();
    const schedulable = {'fajr', 'dhuhr', 'asr', 'maghrib', 'isha'};
    for (var dayOffset = 0; dayOffset < 35; dayOffset++) {
      final date = DateTime(now.year, now.month, now.day + dayOffset);
      final entries = PrayerCalculator.forDate(location, date);
      for (var prayerIndex = 0; prayerIndex < entries.length; prayerIndex++) {
        final prayer = entries[prayerIndex];
        if (!schedulable.contains(prayer.id)) continue;
        if (!(prefs.getBool('adhan_${prayer.id}') ?? true)) continue;
        final localTime = prayer.time;
        final scheduled = tz.TZDateTime(
          tz.local,
          localTime.year,
          localTime.month,
          localTime.day,
          localTime.hour,
          localTime.minute,
        );
        if (!scheduled.isAfter(tz.TZDateTime.now(tz.local))) continue;
        final dateKey = (date.year % 100) * 10000 + date.month * 100 + date.day;
        final id = dateKey * 10 + prayerIndex;
        await _plugin.zonedSchedule(
          id,
          'حان وقت صلاة ${prayer.name}',
          'طريق الهدى — ${location.city}',
          scheduled,
          NotificationDetails(
            android: AndroidNotificationDetails(
              'adhan_${sound.id}',
              'الأذان — ${sound.name}',
              channelDescription: 'تنبيهات مواقيت الصلاة',
              importance: Importance.max,
              priority: Priority.max,
              playSound: true,
              sound: RawResourceAndroidNotificationSound(sound.resource),
            ),
          ),
          androidScheduleMode: mode,
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
        );
      }
    }
  }
}
