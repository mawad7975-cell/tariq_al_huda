import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';

import 'azkar_data.dart';

class AzkarCategoriesScreen extends StatefulWidget {
  final bool duas;

  const AzkarCategoriesScreen({super.key, required this.duas});

  @override
  State<AzkarCategoriesScreen> createState() => _AzkarCategoriesScreenState();
}

class _AzkarCategoriesScreenState extends State<AzkarCategoriesScreen> {
  late final Future<List<AzkarCategory>> _future = loadAzkar();
  String _query = '';

  static bool _isDua(String title) => RegExp('دعاء|الدعاء|أدعية|الاستغفار').hasMatch(title);

  static IconData _icon(String title) {
    if (title.contains('الصباح')) return Icons.wb_sunny;
    if (title.contains('النوم')) return Icons.bedtime;
    if (title.contains('المسجد')) return Icons.mosque;
    if (title.contains('السفر')) return Icons.flight;
    if (title.contains('الطعام')) return Icons.restaurant;
    return Icons.auto_awesome;
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<AzkarCategory>>(
        future: _future,
        builder: (context, snapshot) {
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          final list = snapshot.data!
              .where((c) => _isDua(c.title) == widget.duas && c.title.contains(_query))
              .toList();
          return Column(children: [
            Padding(
              padding: const EdgeInsets.all(8),
              child: TextField(
                decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'ابحث...'),
                onChanged: (v) => setState(() => _query = v.trim()),
              ),
            ),
            Expanded(
              child: GridView.builder(
                padding: const EdgeInsets.all(8),
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 220, mainAxisExtent: 150),
                itemCount: list.length,
                itemBuilder: (context, index) {
                  final category = list[index];
                  return Card(
                    child: InkWell(
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(builder: (_) => AzkarDetailScreen(category: category)),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                          Icon(_icon(category.title), size: 32),
                          const SizedBox(height: 8),
                          Text(category.title, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis),
                          Text('${category.items.length}'),
                        ]),
                      ),
                    ),
                  );
                },
              ),
            ),
          ]);
        },
      );
}

class AzkarDetailScreen extends StatefulWidget {
  final AzkarCategory category;
  final bool autoPlay;
  const AzkarDetailScreen({super.key, required this.category, this.autoPlay = false});

  @override
  State<AzkarDetailScreen> createState() => _AzkarDetailScreenState();
}

class _AzkarDetailScreenState extends State<AzkarDetailScreen> {
  final FlutterTts _tts = FlutterTts();
  int? _speakingIndex;
  String? _ttsError;
  final AudioPlayer _player = AudioPlayer();
  bool _playingRecording = false;

  Future<void> _toggleRecording() async {
    try {
      if (_playingRecording) {
        await _player.pause();
      } else if (_player.state == PlayerState.paused) {
        await _player.resume();
      } else {
        await _tts.stop();
        await _player.play(UrlSource('https://raw.githubusercontent.com/rn0x/Adhkar-json/main${widget.category.audio}'));
      }
    } catch (_) {
      if (mounted) setState(() => _ttsError = 'تعذر تشغيل التسجيل. تأكد من الإنترنت.');
    }
  }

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
    _player.onPlayerStateChanged.listen((state) {
      if (mounted) setState(() => _playingRecording = state == PlayerState.playing);
    });
    if (widget.autoPlay && widget.category.audio != null) _toggleRecording();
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
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.category.title)),
        body: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            if (widget.category.audio != null)
              FilledButton.icon(
                onPressed: _toggleRecording,
                icon: Icon(_playingRecording ? Icons.pause : Icons.play_arrow),
                label: Text(_playingRecording ? 'إيقاف مؤقت' : 'تشغيل القسم كاملاً بصوت مسجّل'),
              ),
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
                      Expanded(child: Text('${index + 1} / ${widget.category.items.length}')),
                      IconButton.filledTonal(
                        tooltip: _speakingIndex == index ? 'إيقاف الاستماع' : 'استمع إلى الذكر',
                        onPressed: () => _toggleSpeech(index),
                        icon: Icon(_speakingIndex == index ? Icons.stop : Icons.volume_up),
                      ),
                    ]),
                    const SizedBox(height: 8),
                    Text(widget.category.items[index].text, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium?.copyWith(height: 1.9)),
                    const SizedBox(height: 8),
                    Text('عدد المرات: ${widget.category.items[index].count}', textAlign: TextAlign.center, style: Theme.of(context).textTheme.labelLarge),
                  ]),
                ),
              ),
          ],
        ),
      );
}
