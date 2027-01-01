import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

class SettingsScreen extends StatelessWidget {
  final bool isDark;
  final ValueChanged<bool> onToggleDark;

  const SettingsScreen({super.key, required this.isDark, required this.onToggleDark});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
      children: [
        Text('الإعدادات', style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 12),
        Card(
          child: SwitchListTile(
            secondary: const Icon(Icons.dark_mode_outlined),
            title: const Text('الوضع الليلي'),
            subtitle: const Text('تبديل مظهر التطبيق'),
            value: isDark,
            onChanged: onToggleDark,
          ),
        ),
        const SizedBox(height: 8),
        Card(
          child: ListTile(
            leading: const Icon(Icons.location_on),
            title: const Text('إعدادات الموقع'),
            subtitle: const Text('إعادة طلب أذونات الموقع'),
            onTap: () async => await Geolocator.requestPermission(),
          ),
        ),
        const SizedBox(height: 8),
        Card(
          child: ListTile(
            leading: const Icon(Icons.verified_user_outlined),
            title: const Text('أصول العمل محفوظة الحقوق'),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => const _RightsScreen()),
            ),
          ),
        ),
      ],
    );
  }
}

class _RightsScreen extends StatelessWidget {
  const _RightsScreen();

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('أصول العمل محفوظة الحقوق')),
        // Pinch to zoom.
        body: InteractiveViewer(
          maxScale: 5,
          child: Center(
            child: Image.asset(
              'assets/rights/rights.png',
              errorBuilder: (_, __, ___) => const Text('الصورة غير موجودة في هذه النسخة'),
            ),
          ),
        ),
      );
}
