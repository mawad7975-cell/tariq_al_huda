import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'ayah_actions.dart';
import 'auto_scroll_panel.dart';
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
  final Map<int, GlobalKey> _verseKeys = {};

  @override
  void initState() {
    super.initState();
    _currentSurah = widget.surah;
    _saveLastRead(widget.initialVerse);
    if (widget.initialVerse > 1) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _jumpTo(widget.initialVerse));
    }
  }

  @override
  void dispose() {
    ayahPlayer.stop();
    _scrollController.dispose();
    super.dispose();
  }

  void _jumpTo(int verse) {
    final target = _verseKeys[verse]?.currentContext;
    if (target != null) {
      Scrollable.ensureVisible(target, alignment: 0.2);
      return;
    }
    if (_scrollController.hasClients) {
      final verses = (_currentSurah['verses'] as List?) ?? [];
      if (verses.isNotEmpty) {
        final ratio = ((verse - 1) / verses.length).clamp(0.0, 1.0);
        final maxScroll = _scrollController.position.maxScrollExtent;
        _scrollController.jumpTo(maxScroll * ratio);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final after = _verseKeys[verse]?.currentContext;
          if (after != null) Scrollable.ensureVisible(after, alignment: 0.2);
        });
      }
    }
  }

  Future<void> _showBookmarks() async {
    final prefs = await SharedPreferences.getInstance();
    final marks = prefs.getStringList(bookmarksKey) ?? [];
    if (!mounted) return;
    final chosen = await showModalBottomSheet<String>(
      context: context,
      builder: (sheet) => marks.isEmpty
          ? const Padding(padding: EdgeInsets.all(24), child: Text('لا توجد علامات بعد'))
          : ListView(children: [
              for (final mark in marks)
                ListTile(
                  leading: const Icon(Icons.bookmark),
                  title: Text(_markLabel(mark)),
                  onTap: () => Navigator.pop(sheet, mark),
                ),
            ]),
    );
    if (chosen == null || !mounted) return;
    final parts = chosen.split(':').map(int.parse).toList();
    final index = widget.allSurahs.indexWhere((s) => s['number'] == parts[0]);
    if (parts[0] != _currentSurah['number']) {
      if (index == -1) return;
      setState(() => _currentSurah = widget.allSurahs[index]);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _jumpTo(parts[1]));
  }

  String _markLabel(String mark) {
    final parts = mark.split(':');
    final match = widget.allSurahs.where((s) => '${s['number']}' == parts[0]);
    final name = match.isEmpty ? parts[0] : match.first['name'];
    return 'سورة $name • الآية ${parts[1]}';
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
            icon: const Icon(Icons.bookmarks),
            tooltip: 'العلامات المرجعية',
            onPressed: _showBookmarks,
          ),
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
            child: Stack(children: [
              ListView.builder(
                controller: _scrollController,
                padding: const EdgeInsets.all(16),
                itemCount: verses.length + 2, // header + verses + footer nav
                itemBuilder: (context, index) {
                  if (index == 0) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(
                          child: Card(
                            elevation: 0,
                            margin: const EdgeInsets.only(bottom: 16),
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
                      ],
                    );
                  }
                  if (index == verses.length + 1) {
                    if (widget.allSurahs.isEmpty) return const SizedBox(height: 56);
                    return Padding(
                      padding: const EdgeInsets.only(top: 12, bottom: 56),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          TextButton.icon(
                            onPressed: num > 1 ? () => _switchSurah(-1) : null,
                            icon: const Icon(Icons.chevron_left),
                            label: const Text('السورة السابقة'),
                          ),
                          TextButton.icon(
                            onPressed: num < 114 ? () => _switchSurah(1) : null,
                            icon: const Icon(Icons.chevron_right),
                            label: const Text('السورة التالية'),
                          ),
                        ],
                      ),
                    );
                  }
                  final vMap = Map<String, dynamic>.from(verses[index - 1] as Map);
                  final vNum = (vMap['number'] ?? index) as int;
                  final vText = (vMap['text'] ?? '').toString();
                  return InkWell(
                    key: _verseKeys.putIfAbsent(vNum, GlobalKey.new),
                    borderRadius: BorderRadius.circular(10),
                    onTap: () {
                      _saveLastRead(vNum);
                      showAyahActions(context, surah: num as int, surahName: name.toString(), ayah: vNum, text: vText);
                    },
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
                },
              ),
              Positioned(left: 4, bottom: 12, child: AutoScrollPanel(controller: _scrollController)),
            ]),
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
