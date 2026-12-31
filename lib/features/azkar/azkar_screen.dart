import 'package:flutter/material.dart';
import '../../core/services/content_package_service.dart';

class AzkarScreen extends StatefulWidget {
  final String sourceUrl;
  final VoidCallback? onOpenLibrary;

  const AzkarScreen({super.key, required this.sourceUrl, this.onOpenLibrary});

  @override
  State<AzkarScreen> createState() => _AzkarScreenState();
}

class _AzkarScreenState extends State<AzkarScreen> with WidgetsBindingObserver {
  final _service = ContentPackageService();
  bool _isLoading = true;
  Map<String, dynamic>? _content;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadContent();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _loadContent();
    }
  }

  Future<void> _loadContent() async {
    setState(() => _isLoading = true);
    final content = await _service.loadInstalledPackageContent('azkar');
    if (mounted) {
      setState(() {
        _content = content;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_content == null || (_content!['items'] is! List) || (_content!['items'] as List).isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(26),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.auto_awesome, size: 58, color: Theme.of(context).colorScheme.primary),
                  const SizedBox(height: 16),
                  Text('الأذكار اليومية', style: Theme.of(context).textTheme.headlineSmall),
                  const SizedBox(height: 12),
                  const Text(
                    'محتوى الأذكار اليومية غير مثبت أو غير متاح حاليًا. يرجى الانتقال إلى شاشة المكتبات لتثبيت الحزمة.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 20),
                  FilledButton.icon(
                    onPressed: widget.onOpenLibrary,
                    icon: const Icon(Icons.local_library),
                    label: const Text('الانتقال إلى شاشة المكتبات'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final items = _content!['items'] as List;

    return RefreshIndicator(
      onRefresh: _loadContent,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('الأذكار اليومية', style: Theme.of(context).textTheme.headlineSmall),
              IconButton(
                icon: const Icon(Icons.refresh),
                tooltip: 'تحديث المحتوى',
                onPressed: _loadContent,
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...items.map((item) {
            final itemMap = Map<String, dynamic>.from(item as Map);
            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      itemMap['title']?.toString() ?? '',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      itemMap['text']?.toString() ?? '',
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(height: 1.6),
                    ),
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}

