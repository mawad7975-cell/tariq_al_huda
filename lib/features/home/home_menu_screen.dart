import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../models/ui_manifest.dart';
import '../worship/worship_library_screen.dart';

class HomeMenuScreen extends StatelessWidget {
  final UiManifest manifest;
  final String? statusMessage;
  final ValueChanged<int> onSelectTab;

  const HomeMenuScreen({
    super.key,
    required this.manifest,
    required this.statusMessage,
    required this.onSelectTab,
  });

  static const _items = [
    (1, 'القرآن الكريم', Icons.menu_book),
    (2, 'الأذكار والسبحة', Icons.auto_awesome),
    (4, 'مواقيت الصلاة', Icons.schedule),
    (5, 'القبلة', Icons.explore),
    (3, 'المكتبة', Icons.local_library),
    (6, 'الإعدادات', Icons.settings),
  ];

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          height: 210,
          decoration: const ShapeDecoration(
            color: AppTheme.emerald,
            shape: RoundedRectangleBorder(
              side: BorderSide(color: AppTheme.gold, width: 2),
              borderRadius: BorderRadius.vertical(
                top: Radius.elliptical(180, 120),
                bottom: Radius.circular(14),
              ),
            ),
          ),
          child: ClipRRect(
            borderRadius: const BorderRadius.vertical(
              top: Radius.elliptical(180, 120),
              bottom: Radius.circular(14),
            ),
            child: Image.asset('assets/brand/logo_3d.png', fit: BoxFit.contain),
          ),
        ),
        const SizedBox(height: 14),
        Card(
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: primary.withValues(alpha: 0.14),
              child: Icon(Icons.water_drop_outlined, color: primary),
            ),
            title: const Text('تعليم الوضوء والصلاة', style: TextStyle(fontWeight: FontWeight.bold)),
            subtitle: const Text('خطوة بخطوة بالصور والصوت دون إنترنت'),
            trailing: const Icon(Icons.chevron_left),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => const WorshipLibraryScreen()),
            ),
          ),
        ),
        const SizedBox(height: 6),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          childAspectRatio: 1.35,
          crossAxisSpacing: 12,
          children: [
            for (final (tab, title, icon) in _items)
              Card(
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => onSelectTab(tab),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      CircleAvatar(
                        radius: 22,
                        backgroundColor: primary.withValues(alpha: 0.12),
                        child: Icon(icon, size: 26, color: primary),
                      ),
                      const SizedBox(height: 8),
                      Text(title, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w600)),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
