import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'prayer_calculator.dart';

part 'adhan_sounds.g.dart';

class AdhanSound {
  final String id;
  final String name;
  final String resource;

  final String credit;

  const AdhanSound(this.id, this.name, this.resource, this.credit);

  static const options = _adhanSounds;
}

class AdhanNotificationService {
  AdhanNotificationService._();
  static final AdhanNotificationService instance = AdhanNotificationService._();

  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  /// Set by main() to react when the user taps a notification.
  static void Function(String? payload)? onTap;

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
    await _plugin.initialize(
      settings: settings,
      onDidReceiveNotificationResponse: (response) => onTap?.call(response.payload),
    );
    final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    for (final sound in AdhanSound.options) {
      // Old channels keep their old sound forever, so remove them.
      await android?.deleteNotificationChannel(channelId: 'adhan_${sound.id}');
      await android?.createNotificationChannel(AndroidNotificationChannel(
        'adhan2_${sound.id}',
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
    // Android 14+ needs a separate permission for the full screen adhan.
    await android?.requestFullScreenIntentPermission();
    return notificationGranted && exactGranted;
  }

  Future<void> stop(int id) => _plugin.cancel(id: id);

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

  /// Fires the selected adhan notification after a few seconds, to test it.
  Future<void> scheduleTest() async {
    await requestAndroidPermissions();
    final id = await selectedSoundId();
    final sound = AdhanSound.options.firstWhere(
      (item) => item.id == id,
      orElse: () => AdhanSound.options.first,
    );
    final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    final canExact = await android?.canScheduleExactNotifications() ?? false;
    final at = tz.TZDateTime.now(tz.local).add(const Duration(seconds: 10));
    await _plugin.zonedSchedule(
      id: 999999999,
      title: 'تجربة الأذان',
      body: 'طريق الهدى',
      scheduledDate: at,
      payload: 'adhan|الظهر|${at.millisecondsSinceEpoch}|999999999',
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          'adhan2_${sound.id}',
          'الأذان — ${sound.name}',
          importance: Importance.max,
          priority: Priority.max,
          sound: RawResourceAndroidNotificationSound(sound.resource),
          category: AndroidNotificationCategory.alarm,
          fullScreenIntent: true,
        ),
      ),
      androidScheduleMode: canExact
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle,
    );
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

    // Cancel only adhan alarms (date-based ids); reminders use other ranges.
    for (final pending in await _plugin.pendingNotificationRequests()) {
      if (pending.id >= 1000000 && pending.id < 10000000) await _plugin.cancel(id: pending.id);
    }
    final now = DateTime.now();
    const schedulable = {'fajr', 'dhuhr', 'asr', 'maghrib', 'isha'};
    for (var dayOffset = 0; dayOffset < 35; dayOffset++) {
      final date = DateTime(now.year, now.month, now.day + dayOffset);
      final entries = PrayerCalculator.forDate(location, date);
      for (var prayerIndex = 0; prayerIndex < entries.length; prayerIndex++) {
        final prayer = entries[prayerIndex];
        if (!schedulable.contains(prayer.id)) continue;
        if (!(prefs.getBool('adhan2_${prayer.id}') ?? true)) continue;
        final scheduled = tz.TZDateTime.from(prayer.time, tz.local);
        if (!scheduled.isAfter(tz.TZDateTime.now(tz.local))) continue;
        final dateKey = (date.year % 100) * 10000 + date.month * 100 + date.day;
        final id = dateKey * 10 + prayerIndex;
        await _plugin.zonedSchedule(
          id: id,
          title: 'حان وقت صلاة ${prayer.name}',
          body: 'طريق الهدى — ${location.city}',
          scheduledDate: scheduled,
          payload: 'adhan|${prayer.name}|${scheduled.millisecondsSinceEpoch}|$id',
          notificationDetails: NotificationDetails(
            android: AndroidNotificationDetails(
              'adhan2_${sound.id}',
              'الأذان — ${sound.name}',
              channelDescription: 'تنبيهات مواقيت الصلاة',
              importance: Importance.max,
              priority: Priority.max,
              playSound: true,
              sound: RawResourceAndroidNotificationSound(sound.resource),
              category: AndroidNotificationCategory.alarm,
              fullScreenIntent: true,
            ),
          ),
          androidScheduleMode: mode,
        );
      }
    }
  }
}
