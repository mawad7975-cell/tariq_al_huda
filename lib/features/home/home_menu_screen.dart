import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../models/ui_manifest.dart';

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
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          height: 220,
          decoration: const ShapeDecoration(
            color: AppTheme.emerald,
            shape: RoundedRectangleBorder(
              side: BorderSide(color: AppTheme.gold, width: 2),
              borderRadius: BorderRadius.vertical(
                top: Radius.elliptical(180, 120),
                bottom: Radius.circular(12),
              ),
            ),
          ),
          child: ClipRRect(
            borderRadius: const BorderRadius.vertical(
              top: Radius.elliptical(180, 120),
              bottom: Radius.circular(12),
            ),
            child: Image.asset('assets/brand/logo_3d.png', fit: BoxFit.contain),
          ),
        ),
        const SizedBox(height: 16),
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
                      Icon(icon, size: 34, color: Theme.of(context).colorScheme.primary),
                      const SizedBox(height: 8),
                      Text(title, textAlign: TextAlign.center),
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
