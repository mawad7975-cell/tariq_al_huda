import 'package:flutter/material.dart';
class AzkarScreen extends StatelessWidget {
  final String sourceUrl;
  const AzkarScreen({super.key, required this.sourceUrl});
  @override
  Widget build(BuildContext context) => Center(child: Padding(padding: const EdgeInsets.all(24),
    child: Card(child: Padding(padding: const EdgeInsets.all(26), child: Column(mainAxisSize: MainAxisSize.min, children: [
      Icon(Icons.auto_awesome, size: 58, color: Theme.of(context).colorScheme.primary),
      const SizedBox(height: 16), Text('الأذكار والأدعية', style: Theme.of(context).textTheme.headlineSmall),
      const SizedBox(height: 12),
      const Text('يمكن تثبيت حزم الأذكار والأدعية من شاشة المكتبات لتبقى متاحة دون اتصال بالإنترنت.', textAlign: TextAlign.center),
    ])))));
}
