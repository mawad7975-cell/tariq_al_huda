import 'package:flutter/material.dart';
class QuranScreen extends StatelessWidget {
  final String sourceUrl;
  const QuranScreen({super.key, required this.sourceUrl});
  @override
  Widget build(BuildContext context) => _OfflineGuide(
    icon: Icons.menu_book, title: 'القرآن الكريم',
    text: 'محتوى القرآن وإصداراته متاحة من شاشة المكتبات. افتح المكتبة وثبّت حزمة القرآن لاستخدام المحتوى المحفوظ دون اتصال.',
  );
}
class _OfflineGuide extends StatelessWidget {
  final IconData icon; final String title; final String text;
  const _OfflineGuide({required this.icon, required this.title, required this.text});
  @override
  Widget build(BuildContext context) => Center(child: Padding(padding: const EdgeInsets.all(24),
    child: Card(child: Padding(padding: const EdgeInsets.all(26), child: Column(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, size: 58, color: Theme.of(context).colorScheme.primary), const SizedBox(height: 16),
      Text(title, style: Theme.of(context).textTheme.headlineSmall), const SizedBox(height: 12),
      Text(text, textAlign: TextAlign.center),
    ])))));
}
