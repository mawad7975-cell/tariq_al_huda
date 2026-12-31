import 'package:flutter/material.dart';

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

  static const _icons = [Icons.menu_book, Icons.auto_awesome, Icons.local_library, Icons.settings];

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
      children: [
        _WelcomeCard(appName: manifest.appName),
        if (statusMessage != null) ...[
          const SizedBox(height: 4),
          Card(
            color: Theme.of(context).colorScheme.secondaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  const Icon(Icons.check_circle_outline),
                  const SizedBox(width: 10),
                  Expanded(child: Text(statusMessage!)),
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 12),
        Text('الوصول السريع', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),
        ...List.generate(manifest.menuItems.length, (index) {
          final targetTab = index + 1;
          final safeTarget = targetTab.clamp(0, 4);
          return Card(
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
              leading: CircleAvatar(child: Icon(_icons[index % _icons.length])),
              title: Text(manifest.menuItems[index]),
              subtitle: const Text('اضغط للفتح'),
              trailing: const Icon(Icons.chevron_left),
              onTap: () => onSelectTab(safeTarget),
            ),
          );
        }),
      ],
    );
  }
}

class _WelcomeCard extends StatelessWidget {
  final String appName;
  const _WelcomeCard({required this.appName});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      color: colors.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.mosque, size: 42, color: colors.primary),
            const SizedBox(height: 14),
            Text('مرحبًا بك في', style: Theme.of(context).textTheme.titleMedium),
            Text(appName, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            const Text('رفيقك اليومي للقرآن والذكر والمعرفة.'),
          ],
        ),
      ),
    );
  }
}
