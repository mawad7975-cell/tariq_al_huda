import 'package:flutter/material.dart';
import '../../core/services/content_package_service.dart';

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key});
  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  final _service = ContentPackageService();
  late Future<List<ContentPackage>> _catalog;
  final Map<String, double> _progress = {};
  final Set<String> _loading = {};
  final Map<String, Map<String, dynamic>?> _installed = {};
  final Map<String, String> _errors = {};

  @override
  void initState() { super.initState(); _catalog = _service.catalog(); _refreshInstalled(); }

  Future<void> _refreshInstalled() async {
    final packages = await _catalog;
    for (final p in packages) { 
      final isRealInstalled = await _service.installed(p.id) != null;
      if (isRealInstalled) {
        _installed[p.id] = await _service.installed(p.id);
      } else {
        _installed[p.id] = null;
      }
    }
    if (mounted) setState(() {});
  }

  Future<void> _install(ContentPackage p) async {
    setState(() { _loading.add(p.id); _progress[p.id] = 0; _errors.remove(p.id); });
    try {
      await _service.install(p, onProgress: (v) { if (mounted) setState(() => _progress[p.id] = v); });
      _installed[p.id] = await _service.installed(p.id);
    } catch (e) {
      _errors[p.id] = 'تعذر التثبيت: $e';
    } finally {
      if (mounted) setState(() { _loading.remove(p.id); });
    }
  }

  Future<void> _remove(ContentPackage p) async {
    await _service.uninstall(p.id);
    if (!mounted) return;
    setState(() => _installed[p.id] = null);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<ContentPackage>>(
    future: _catalog,
    builder: (context, snapshot) {
      if (snapshot.hasError) return Center(child: Text('تعذر فتح فهرس المكتبات: ${snapshot.error}'));
      if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('مكتبات المحتوى', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 6),
          const Text('ثبّت الحزم مرة واحدة لتستخدم محتواها دون اتصال بالإنترنت.'),
          const SizedBox(height: 14),
          ...snapshot.data!.map((p) {
            final isInstalled = _installed[p.id] != null;
            final busy = _loading.contains(p.id);
            return Card(child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  CircleAvatar(child: Icon(p.id == 'quran' ? Icons.menu_book : p.id == 'azkar' ? Icons.auto_awesome : Icons.volunteer_activism)),
                  const SizedBox(width: 12),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(p.title, style: Theme.of(context).textTheme.titleMedium),
                    Text('الإصدار ${p.version} • ${p.sizeLabel}', style: Theme.of(context).textTheme.bodySmall),
                  ])),
                  Chip(avatar: Icon(isInstalled ? Icons.check_circle : busy ? Icons.downloading : Icons.cloud_download, size: 16),
                    label: Text(isInstalled ? 'مثبّتة' : busy ? 'جاري التحميل' : 'غير محمّلة')),
                ]),
                const SizedBox(height: 10),
                Text(p.description),
                if (busy) ...[const SizedBox(height: 12), LinearProgressIndicator(value: (_progress[p.id] ?? 0) > 0 ? _progress[p.id] : null)],
                if (_errors[p.id] != null) ...[
                  const SizedBox(height: 8), Text(_errors[p.id]!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                ],
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(child: FilledButton.icon(
                    onPressed: busy || isInstalled ? null : () => _install(p),
                    icon: busy ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.download),
                    label: Text(busy ? 'جاري التحميل...' : _errors[p.id] != null ? 'إعادة المحاولة' : 'تحميل وتثبيت'),
                  )),
                  if (isInstalled) ...[
                    const SizedBox(width: 8),
                    IconButton(tooltip: 'إلغاء التثبيت', onPressed: () => _remove(p), icon: const Icon(Icons.delete_outline)),
                  ],
                ]),
                if (isInstalled) _InstalledContent(record: _installed[p.id]!),
              ]),
            ));
          }),
        ],
      );
    },
  );
}

class _InstalledContent extends StatelessWidget {
  final Map<String, dynamic> record;
  const _InstalledContent({required this.record});
  @override
  Widget build(BuildContext context) {
    final content = Map<String, dynamic>.from(record['content'] as Map? ?? {});
    final items = content['items'];
    final surahs = content['surahs'];
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        title: const Text('عرض المحتوى المثبّت'),
        children: [
          if (items is List) ...items.map((e) => ListTile(
            title: Text(e['title']?.toString() ?? ''),
            subtitle: Text(e['text']?.toString() ?? ''),
          )),
          if (surahs is List) ...surahs.map((s) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(s['name']?.toString() ?? '', style: Theme.of(context).textTheme.titleMedium),
            ...((s['verses'] as List? ?? []).map((v) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Text('${v['number']}. ${v['text']}', textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
            ))),
          ])),
        ],
      ),
    );
  }
}
