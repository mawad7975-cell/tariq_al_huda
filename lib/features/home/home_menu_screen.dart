import 'dart:math' as math;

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
          child: CustomPaint(
            painter: const _StarPainter(),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.mosque, size: 48, color: AppTheme.gold),
                const SizedBox(height: 8),
                Text(manifest.appName,
                    style: const TextStyle(fontSize: 30, fontWeight: FontWeight.bold, color: Color(0xFFF6EEDB))),
                const Text('رفيقك للقرآن والذكر', style: TextStyle(color: Color(0xFFF6EEDB))),
              ],
            ),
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

/// Faint eight-pointed stars: two squares rotated 45 degrees.
class _StarPainter extends CustomPainter {
  const _StarPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..color = AppTheme.gold.withValues(alpha: 0.18);
    for (double x = 28; x < size.width; x += 56) {
      for (double y = 80; y < size.height; y += 56) {
        for (final angle in [0.0, math.pi / 4]) {
          canvas.save();
          canvas.translate(x, y);
          canvas.rotate(angle);
          canvas.drawRect(Rect.fromCircle(center: Offset.zero, radius: 18), paint);
          canvas.restore();
        }
      }
    }
  }

  @override
  bool shouldRepaint(_StarPainter oldDelegate) => false;
}
