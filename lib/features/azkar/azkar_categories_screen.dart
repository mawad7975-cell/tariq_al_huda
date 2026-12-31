import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';

import 'azkar_data.dart';

class AzkarCategoriesScreen extends StatelessWidget {
  const AzkarCategoriesScreen({super.key});

  @override
  Widget build(BuildContext context) => ListView.builder(
        padding: const EdgeInsets.all(8),
        itemCount: azkarCategories.length,
        itemBuilder: (context, index) {
          final category = azkarCategories[index];
          return Card(
            child: ListTile(
              leading: const Icon(Icons.auto_awesome),
              title: Text(category.title),
              subtitle: Text('${category.items.length} أذكار وأدعية'),
              trailing: const Icon(Icons.arrow_forward_ios),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute<void>(builder: (_) => AzkarDetailScreen(category: category)),
              ),
            ),
          );
        },
      );
}

class AzkarDetailScreen extends StatefulWidget {
  final AzkarCategory category;
  const AzkarDetailScreen({super.key, required this.category});

  @override
  State<AzkarDetailScreen> createState() => _AzkarDetailScreenState();
}

class _AzkarDetailScreenState extends State<AzkarDetailScreen> {
  final FlutterTts _tts = FlutterTts();
  int? _speakingIndex;
  String? _ttsError;

  @override
  void initState() {
    super.initState();
    _tts.setStartHandler(() {
      if (mounted) setState(() => _ttsError = null);
    });
    _tts.setCompletionHandler(() {
      if (mounted) setState(() => _speakingIndex = null);
    });
    _tts.setCancelHandler(() {
      if (mounted) setState(() => _speakingIndex = null);
    });
    _tts.setErrorHandler((message) {
      if (mounted) {
        setState(() {
          _speakingIndex = null;
          _ttsError = 'تعذر تشغيل النطق. تأكد من تثبيت صوت عربي في إعدادات تحويل النص إلى كلام.';
        });
      }
    });
    _configureArabicVoice();
  }

  Future<void> _configureArabicVoice() async {
    try {
      final languages = (await _tts.getLanguages).map((e) => e.toString()).toList();
      final arabic = languages.firstWhere((language) => language.toLowerCase().startsWith('ar'), orElse: () => 'ar-SA');
      await _tts.setLanguage(arabic);
      await _tts.setSpeechRate(0.42);
      await _tts.setPitch(1.0);
    } catch (_) {
      // Use the system voice if the engine does not expose a language list.
    }
  }

  Future<void> _toggleSpeech(int index) async {
    if (_speakingIndex == index) {
      await _tts.stop();
      if (mounted) setState(() => _speakingIndex = null);
      return;
    }
    await _tts.stop();
    if (!mounted) return;
    setState(() {
      _speakingIndex = index;
      _ttsError = null;
    });
    try {
      await _tts.speak(widget.category.items[index].text);
    } catch (_) {
      if (mounted) {
        setState(() {
          _speakingIndex = null;
          _ttsError = 'تعذر تشغيل النطق. تحقق من وجود محرك نطق عربي على الجهاز.';
        });
      }
    }
  }

  @override
  void dispose() {
    _tts.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.category.title)),
        body: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            const Padding(
              padding: EdgeInsets.all(8),
              child: Text('اضغط زر الصوت للاستماع؛ يعتمد النطق على محرك الصوت العربي المثبّت في الجهاز.'),
            ),
            if (_ttsError != null)
              Padding(
                padding: const EdgeInsets.all(8),
                child: Text(_ttsError!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ),
            for (var index = 0; index < widget.category.items.length; index++)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Row(children: [
                      Expanded(child: Text(widget.category.items[index].title, style: Theme.of(context).textTheme.titleMedium)),
                      IconButton.filledTonal(
                        tooltip: _speakingIndex == index ? 'إيقاف الاستماع' : 'استمع إلى الذكر',
                        onPressed: () => _toggleSpeech(index),
                        icon: Icon(_speakingIndex == index ? Icons.stop : Icons.volume_up),
                      ),
                    ]),
                    const SizedBox(height: 8),
                    Text(widget.category.items[index].text, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium?.copyWith(height: 1.9)),
                    const SizedBox(height: 8),
                    Text(widget.category.items[index].count, textAlign: TextAlign.center, style: Theme.of(context).textTheme.labelLarge),
                  ]),
                ),
              ),
          ],
        ),
      );
}
