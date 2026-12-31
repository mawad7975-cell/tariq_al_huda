import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'quran_audio_player_bar.dart';

class QuranReaderScreen extends StatefulWidget {
  final Map<String, dynamic> surah;
  final int initialVerse;
  final List<Map<String, dynamic>> allSurahs;

  const QuranReaderScreen({
    super.key,
    required this.surah,
    this.initialVerse = 1,
    this.allSurahs = const [],
  });

  @override
  State<QuranReaderScreen> createState() => _QuranReaderScreenState();
}

class _QuranReaderScreenState extends State<QuranReaderScreen> {
  late Map<String, dynamic> _currentSurah;
  final ScrollController _scrollController = ScrollController();
  double _fontSize = 22.0;

  @override
  void initState() {
    super.initState();
    _currentSurah = widget.surah;
    _saveLastRead(widget.initialVerse);
  }

  Future<void> _saveLastRead(int verseNum) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('last_read_surah', _currentSurah['number']);
    await prefs.setInt('last_read_verse', verseNum);
  }

  void _switchSurah(int delta) {
    if (widget.allSurahs.isEmpty) return;
    int currentIndex = widget.allSurahs.indexWhere((s) => s['number'] == _currentSurah['number']);
    if (currentIndex != -1) {
      int newIndex = currentIndex + delta;
      if (newIndex >= 0 && newIndex < widget.allSurahs.length) {
        setState(() {
          _currentSurah = widget.allSurahs[newIndex];
        });
        _saveLastRead(1);
        if (_scrollController.hasClients) {
          _scrollController.jumpTo(0);
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final name = _currentSurah['name'] ?? '';
    final num = _currentSurah['number'] ?? 1;
    final type = _currentSurah['type'] ?? 'مكية';
    final verses = (_currentSurah['verses'] as List?) ?? [];

    return Scaffold(
      appBar: AppBar(
        title: Text('سورة $name'),
        actions: [
          IconButton(
            icon: const Icon(Icons.text_increase),
            tooltip: 'تكبير الخط',
            onPressed: () => setState(() => _fontSize = (_fontSize < 36) ? _fontSize + 2 : _fontSize),
          ),
          IconButton(
            icon: const Icon(Icons.text_decrease),
            tooltip: 'تصغير الخط',
            onPressed: () => setState(() => _fontSize = (_fontSize > 16) ? _fontSize - 2 : _fontSize),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              controller: _scrollController,
              padding: const EdgeInsets.all(16),
              children: [
                Center(
                  child: Card(
                    elevation: 2,
                    margin: const EdgeInsets.only(bottom: 20),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                      child: Text(
                        'سورة $name • $type • عدد آياتها ${verses.length}',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                    ),
                  ),
                ),
                if (num != 1 && num != 9)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 20),
                    child: Text(
                      'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontFamily: 'AmiriQuran', fontSize: 24),
                    ),
                  ),
                ...verses.map((v) {
                  final vMap = Map<String, dynamic>.from(v as Map);
                  final vNum = vMap['number'] ?? 1;
                  final vText = vMap['text'] ?? '';
                  return InkWell(
                    onTap: () => _saveLastRead(vNum),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                      child: Text(
                        '$vText ﴿$vNum﴾',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'AmiriQuran',
                          fontSize: _fontSize,
                          height: 2.0,
                                                  ),
                      ),
                    ),
                  );
                }),
                if (widget.allSurahs.isNotEmpty)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      TextButton(
                        onPressed: num > 1 ? () => _switchSurah(-1) : null,
                        child: const Text('السورة السابقة'),
                      ),
                      TextButton(
                        onPressed: num < 114 ? () => _switchSurah(1) : null,
                        child: const Text('السورة التالية'),
                      ),
                    ],
                  ),
              ],
            ),
          ),
          QuranAudioPlayerBar(
            surahNumber: num,
            surahName: name,
          ),
        ],
      ),
    );
  }
}
