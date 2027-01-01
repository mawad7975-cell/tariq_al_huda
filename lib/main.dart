import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/services/adhan_notification_service.dart';
import 'core/services/reminder_service.dart';
import 'core/theme/app_theme.dart';
import 'features/adhan/adhan_screen.dart';
import 'features/azkar/azkar_categories_screen.dart';
import 'features/azkar/azkar_data.dart';
import 'features/azkar/azkar_screen.dart';
import 'features/home/home_menu_screen.dart';
import 'features/library/library_screen.dart';
import 'features/prayer/prayer_times_screen.dart';
import 'features/qibla/qibla_compass_screen.dart';
import 'features/quran/quran_screen.dart';
import 'features/settings/settings_screen.dart';
import 'models/ui_manifest.dart';

final navigatorKey = GlobalKey<NavigatorState>();

Future<void> _openFromNotification(String? payload) async {
  final parts = payload?.split('|') ?? const [];
  if (parts.length == 4 && parts[0] == 'adhan') {
    final time = DateTime.fromMillisecondsSinceEpoch(int.parse(parts[2]));
    // A notification tapped hours later should just open the app.
    if (DateTime.now().difference(time) > const Duration(minutes: 30)) return;
    navigatorKey.currentState?.push(MaterialPageRoute<void>(
      builder: (_) => AdhanScreen(prayer: parts[1], time: time, notificationId: int.parse(parts[3])),
    ));
    return;
  }
  if (payload != 'azkar') return;
  final category = (await loadAzkar()).firstWhere((c) => c.title.contains('الصباح'));
  navigatorKey.currentState?.push(
    MaterialPageRoute<void>(builder: (_) => AzkarDetailScreen(category: category, autoPlay: true)),
  );
}

Future<void> _handleLaunch() async {
  try {
    await AdhanNotificationService.instance.initialize();
    await ReminderService.migrate();
    final details = await FlutterLocalNotificationsPlugin().getNotificationAppLaunchDetails();
    if (details?.didNotificationLaunchApp ?? false) {
      await _openFromNotification(details!.notificationResponse?.payload);
    }
  } catch (_) {
    // Notifications are unavailable (for example in widget tests).
  }
}

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  AdhanNotificationService.onTap = _openFromNotification;
  runApp(const TariqAlHudaApp());
  _handleLaunch();
}

class TariqAlHudaApp extends StatefulWidget {
  const TariqAlHudaApp({super.key});
  @override
  State<TariqAlHudaApp> createState() => _TariqAlHudaAppState();
}

class _TariqAlHudaAppState extends State<TariqAlHudaApp> {
  final UiManifest _manifest = const UiManifest(
    appName: 'طريق الهدى',
    primaryColorHex: 0xFF1B5E20,
    menuItems: ['القرآن الكريم', 'الأذكار اليومية', 'المكتبة الإسلامية', 'مواقيت الصلاة', 'قبلة الصلاة', 'الإعدادات'],
    quranSourceUrl: '',
    azkarSourceUrl: '',
    librarySourceUrl: '',
  );
  bool _isDark = true;
  int _currentIndex = 0;
  static const _navTabs = [0, 1, 2, 4, 5];

  @override
  void initState() {
    super.initState();
    _loadAppearance();
  }

  Future<void> _loadAppearance() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() => _isDark = prefs.getBool('dark_mode') ?? true);
  }

  Future<void> _setDarkMode(bool value) async {
    setState(() => _isDark = value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('dark_mode', value);
  }

  @override
  Widget build(BuildContext context) {
    final screens = [
      HomeMenuScreen(manifest: _manifest, statusMessage: null, onSelectTab: (i) => setState(() => _currentIndex = i)),
      QuranScreen(sourceUrl: '', onOpenLibrary: () => setState(() => _currentIndex = 3)),
      AzkarScreen(sourceUrl: '', onOpenLibrary: () => setState(() => _currentIndex = 3)),
      const LibraryScreen(),
      const PrayerTimesScreen(),
      const QiblaCompassScreen(),
      SettingsScreen(
        isDark: _isDark,
        onToggleDark: _setDarkMode,
      ),
    ];
    return MaterialApp(
      navigatorKey: navigatorKey,
      debugShowCheckedModeBanner: false,
      title: 'طريق الهدى',
      theme: AppTheme.buildTheme(primaryColorHex: _manifest.primaryColorHex, isDark: _isDark),
      builder: (context, child) => Directionality(textDirection: TextDirection.rtl, child: child!),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          appBar: _currentIndex == 4 || _currentIndex == 5 ? null : AppBar(title: const Text('طريق الهدى')),
          body: IndexedStack(index: _currentIndex, children: screens),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _navTabs.contains(_currentIndex) ? _navTabs.indexOf(_currentIndex) : 0,
            onDestinationSelected: (i) => setState(() => _currentIndex = _navTabs[i]),
            destinations: const [
              NavigationDestination(icon: Icon(Icons.mosque), label: 'الرئيسية'),
              NavigationDestination(icon: Icon(Icons.menu_book), label: 'القرآن'),
              NavigationDestination(icon: Icon(Icons.auto_awesome), label: 'الأذكار'),
              NavigationDestination(icon: Icon(Icons.schedule), label: 'المواقيت'),
              NavigationDestination(icon: Icon(Icons.explore), label: 'القبلة'),
            ],
          ),
        ),
      ),
    );
  }
}
