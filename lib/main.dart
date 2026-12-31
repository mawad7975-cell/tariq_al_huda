import 'package:flutter/material.dart';
import 'core/theme/app_theme.dart';
import 'core/services/drive_ui_loader.dart';
import 'features/prayer/prayer_times_screen.dart';
import 'features/qibla/qibla_compass_screen.dart';
import 'features/azkar/azkar_screen.dart';
import 'features/home/home_menu_screen.dart';
import 'features/library/library_screen.dart';
import 'features/quran/quran_screen.dart';
import 'features/settings/settings_screen.dart';
import 'models/ui_manifest.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const TariqAlHudaApp());
}

class TariqAlHudaApp extends StatefulWidget {
  const TariqAlHudaApp({super.key});
  @override
  State<TariqAlHudaApp> createState() => _TariqAlHudaAppState();
}

class _TariqAlHudaAppState extends State<TariqAlHudaApp> {
  UiManifest _manifest = const UiManifest(
    appName: 'طريق الهدى', primaryColorHex: 0xFF1B5E20,
    menuItems: ['القرآن الكريم', 'الأذكار اليومية', 'المكتبة الإسلامية', 'مواقيت الصلاة', 'قبلة الصلاة', 'الإعدادات'],
    quranSourceUrl: '', azkarSourceUrl: '', librarySourceUrl: '',
  );
  bool _isDark = false;
  int _currentIndex = 0;
  String _driveLink = '';
  String? _syncMessage;
  final _loader = const DriveUiLoader();

  Future<void> _syncFromDrive(String link) async {
    // External UI sync is optional; the bundled manifest remains active on any failure.
    try {
      final loaded = await _loader.fetchManifest(link);
      if (!mounted) return;
      setState(() { _driveLink = link.trim(); _manifest = loaded; _syncMessage = 'تمت المزامنة بنجاح'; });
    } catch (e) {
      if (!mounted) return;
      setState(() => _syncMessage = 'تعذرت المزامنة الاختيارية؛ يستمر التطبيق بالإعدادات المحلية. ($e)');
    }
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
      SettingsScreen(initialDriveLink: _driveLink, isDark: _isDark,
        onToggleDark: (v) => setState(() => _isDark = v), onSyncDrive: _syncFromDrive,
        syncMessage: _syncMessage),
    ];
    return MaterialApp(
      debugShowCheckedModeBanner: false, title: _manifest.appName,
      theme: AppTheme.buildTheme(primaryColorHex: _manifest.primaryColorHex, isDark: _isDark),
      locale: const Locale('ar'),
      home: Directionality(textDirection: TextDirection.rtl, child: Scaffold(
        appBar: AppBar(title: Text(_manifest.appName)),
        body: IndexedStack(index: _currentIndex, children: screens),
        bottomNavigationBar: NavigationBar(selectedIndex: _currentIndex,
          onDestinationSelected: (i) => setState(() => _currentIndex = i),
            destinations: const [
              NavigationDestination(icon: Icon(Icons.grid_view), label: 'الرئيسية'),
              NavigationDestination(icon: Icon(Icons.menu_book), label: 'القرآن'),
              NavigationDestination(icon: Icon(Icons.auto_awesome), label: 'الأذكار'),
              NavigationDestination(icon: Icon(Icons.local_library), label: 'المكتبة'),
              NavigationDestination(icon: Icon(Icons.alarm), label: 'المواقيت'),
              NavigationDestination(icon: Icon(Icons.explore), label: 'القبلة'),
              NavigationDestination(icon: Icon(Icons.settings), label: 'الإعدادات'),
            ]),
      )),
    );
  }
}

