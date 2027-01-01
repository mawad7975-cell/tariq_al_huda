import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;

import 'adhan_notification_service.dart';

/// Salawat and morning/evening azkar reminders. Each has a fixed id, so
/// rescheduling replaces it instead of duplicating it.
class ReminderService {
  static const salawatId = 500, morningId = 501, eveningId = 502;
  static final _plugin = FlutterLocalNotificationsPlugin();

  static Future<void> _prepare() async {
    await AdhanNotificationService.instance.initialize();
    await AdhanNotificationService.instance.requestAndroidPermissions();
  }

  static Future<AndroidScheduleMode> _mode() async {
    final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    return (await android?.canScheduleExactNotifications() ?? false)
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;
  }

  // A channel keeps its first sound forever: use a new channel id to change it.
  static NotificationDetails _details(String channel, String name, String sound) => NotificationDetails(
        android: AndroidNotificationDetails(
          channel,
          name,
          importance: Importance.high,
          priority: Priority.high,
          playSound: true,
          sound: RawResourceAndroidNotificationSound(sound),
        ),
      );

  static final _salawatDetails = _details('salawat_v2', 'الصلاة على النبي', 'reminder_salawat');
  static final _azkarDetails = _details('azkar_v2', 'أذكار الصباح والمساء', 'reminder_azkar');

  /// Moves reminders saved by older versions to the new sound channels (once).
  static Future<void> migrate() async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool('reminder_sound_v2') ?? false) return;
    await AdhanNotificationService.instance.initialize();
    final salawat = prefs.getInt('salawat_minutes') ?? 0;
    if (salawat > 0) await _scheduleSalawat(salawat);
    for (final id in [morningId, eveningId]) {
      final time = prefs.getInt('azkar_time_$id');
      if (time != null) await _scheduleAzkar(id, time);
    }
    await prefs.setBool('reminder_sound_v2', true);
  }

  /// [minutes] of 0 turns the reminder off.
  static Future<void> setSalawat(int minutes) async {
    await _prepare();
    await (await SharedPreferences.getInstance()).setInt('salawat_minutes', minutes);
    await _plugin.cancel(id: salawatId);
    if (minutes > 0) await _scheduleSalawat(minutes);
  }

  static Future<void> _scheduleSalawat(int minutes) async {
    await _plugin.periodicallyShowWithDuration(
      id: salawatId,
      title: 'صلِّ على النبي ﷺ',
      body: 'اللهم صلِّ وسلم على نبينا محمد',
      repeatDurationInterval: Duration(minutes: minutes),
      notificationDetails: _salawatDetails,
      androidScheduleMode: await _mode(),
    );
  }

  /// Daily at [minuteOfDay]; null turns it off.
  static Future<void> setAzkar(int id, int? minuteOfDay) async {
    await _prepare();
    final prefs = await SharedPreferences.getInstance();
    await _plugin.cancel(id: id);
    if (minuteOfDay == null) {
      await prefs.remove('azkar_time_$id');
      return;
    }
    await prefs.setInt('azkar_time_$id', minuteOfDay);
    await _scheduleAzkar(id, minuteOfDay);
  }

  static Future<void> _scheduleAzkar(int id, int minuteOfDay) async {
    final now = tz.TZDateTime.now(tz.local);
    var at = tz.TZDateTime(tz.local, now.year, now.month, now.day, minuteOfDay ~/ 60, minuteOfDay % 60);
    if (!at.isAfter(now)) at = at.add(const Duration(days: 1));
    await _plugin.zonedSchedule(
      id: id,
      title: id == morningId ? 'أذكار الصباح' : 'أذكار المساء',
      body: 'اضغط للاستماع',
      scheduledDate: at,
      notificationDetails: _azkarDetails,
      androidScheduleMode: await _mode(),
      matchDateTimeComponents: DateTimeComponents.time,
      payload: 'azkar',
    );
  }
}
