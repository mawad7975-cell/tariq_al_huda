import 'package:flutter/material.dart';
import '../../core/services/content_package_service.dart';

class QuranScreen extends StatefulWidget {
  final String sourceUrl;
  final VoidCallback? onOpenLibrary;

  const QuranScreen({super.key, required this.sourceUrl, this.onOpenLibrary});

  @override
  State<QuranScreen> createState() => _QuranScreenState();
}

class _QuranScreenState extends State<QuranScreen> with WidgetsBindingObserver {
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
    final content = await _service.loadInstalledPackageContent('quran');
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

    if (_content == null || (_content!['surahs'] is! List) || (_content!['surahs'] as List).isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(26),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.menu_book, size: 58, color: Theme.of(context).colorScheme.primary),
                  const SizedBox(height: 16),
                  Text('القرآن الكريم', style: Theme.of(context).textTheme.headlineSmall),
                  const SizedBox(height: 12),
                  const Text(
                    'محتوى القرآن الكريم غير مثبت أو غير متاح حاليًا. يرجى الانتقال إلى شاشة المكتبات لتثبيت الحزمة.',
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

    final surahs = _content!['surahs'] as List;

    return RefreshIndicator(
      onRefresh: _loadContent,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('القرآن الكريم', style: Theme.of(context).textTheme.headlineSmall),
              IconButton(
                icon: const Icon(Icons.refresh),
                tooltip: 'تحديث المحتوى',
                onPressed: _loadContent,
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...surahs.map((s) {
            final surahMap = Map<String, dynamic>.from(s as Map);
            final verses = surahMap['verses'] as List? ?? [];
            return Card(
              margin: const EdgeInsets.only(bottom: 16),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'سورة ${surahMap['name'] ?? ''}',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                      textAlign: TextAlign.center,
                    ),
                    const Divider(height: 24),
                    ...verses.map((v) {
                      final verseMap = Map<String, dynamic>.from(v as Map);
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Text(
                          '${verseMap['text']} ﴿${verseMap['number']}﴾',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(height: 1.8),
                        ),
                      );
                    }),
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

