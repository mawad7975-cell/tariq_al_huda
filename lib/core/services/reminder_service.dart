import 'package:flutter/services.dart';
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

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails('reminders', 'التذكيرات', importance: Importance.high, priority: Priority.high),
  );

  static const _salawatDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      'salawat_voice',
      'الصلاة على النبي',
      importance: Importance.high,
      priority: Priority.high,
      sound: RawResourceAndroidNotificationSound('salli_ala_muhammad'),
    ),
  );

  /// [minutes] of 0 turns the reminder off.
  static Future<void> setSalawat(int minutes) async {
    await _prepare();
    await (await SharedPreferences.getInstance()).setInt('salawat_minutes', minutes);
    await _plugin.cancel(id: salawatId);
    if (minutes <= 0) return;
    final mode = await _mode();
    Future<void> show(NotificationDetails details) => _plugin.periodicallyShowWithDuration(
          id: salawatId,
          title: 'صلِّ على النبي ﷺ',
          body: 'اللهم صلِّ وسلم على نبينا محمد',
          repeatDurationInterval: Duration(minutes: minutes),
          notificationDetails: details,
          androidScheduleMode: mode,
        );
    try {
      await show(_salawatDetails);
    } on PlatformException {
      // Built without the recording: use the default sound.
      await show(_details);
    }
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
    final now = tz.TZDateTime.now(tz.local);
    var at = tz.TZDateTime(tz.local, now.year, now.month, now.day, minuteOfDay ~/ 60, minuteOfDay % 60);
    if (!at.isAfter(now)) at = at.add(const Duration(days: 1));
    await _plugin.zonedSchedule(
      id: id,
      title: id == morningId ? 'أذكار الصباح' : 'أذكار المساء',
      body: 'اضغط للاستماع',
      scheduledDate: at,
      notificationDetails: _details,
      androidScheduleMode: await _mode(),
      matchDateTimeComponents: DateTimeComponents.time,
      payload: 'azkar',
    );
  }
}
