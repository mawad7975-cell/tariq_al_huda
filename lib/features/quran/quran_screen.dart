import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'quran_audio_service.dart';
import 'quran_reader_screen.dart';

class QuranScreen extends StatefulWidget {
  final String sourceUrl;
  final VoidCallback? onOpenLibrary;

  const QuranScreen({super.key, required this.sourceUrl, this.onOpenLibrary});

  @override
  State<QuranScreen> createState() => _QuranScreenState();
}

class _QuranScreenState extends State<QuranScreen> {
  String _searchQuery = '';
  String _filterType = 'الكل'; // 'الكل', 'مكية', 'مدنية'
  int? _lastReadSurah;
  int? _lastReadVerse;
  List<Map<String, dynamic>> _surahs = [];
  bool _isLoading = true;
  final QuranAudioService _audioService = QuranAudioService();
  final Set<int> _downloadedSurahs = {};
  final Set<int> _downloadingSurahs = {};
  final Map<int, double> _downloadProgress = {};

  @override
  void initState() {
    super.initState();
    _loadSurahs();
    _loadLastRead();
  }

  Future<void> _loadLastRead() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _lastReadSurah = prefs.getInt('last_read_surah');
      _lastReadVerse = prefs.getInt('last_read_verse');
    });
  }

  Future<void> _loadSurahs() async {
    try {
      final jsonStr = await DefaultAssetBundle.of(context).loadString('assets/content_packages.json');
      final data = json.decode(jsonStr);
      final packages = data['packages'] as List;
      final quranPkg = packages.firstWhere((p) => p['id'] == 'quran', orElse: () => null);
      if (quranPkg != null && quranPkg['content'] != null && quranPkg['content']['surahs'] != null) {
        final list = (quranPkg['content']['surahs'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
        if (list.length < 114) {
          _populateFullSurahs(list);
        } else {
          setState(() {
            _surahs = list;
            _isLoading = false;
          });
          _refreshDownloadedSurahs();
        }
        return;
      }
    } catch (_) {}

    _populateFullSurahs([]);
  }

  void _populateFullSurahs(List<Map<String, dynamic>> existing) {
    Map<int, Map<String, dynamic>> mapExisting = {};
    for (var s in existing) {
      if (s['number'] != null) {
        mapExisting[s['number'] as int] = s;
      }
    }

    final full = List.generate(114, (i) {
      int num = i + 1;
      if (mapExisting.containsKey(num)) {
        var existingSurah = mapExisting[num]!;
        if (existingSurah['type'] == null) {
          existingSurah['type'] = _isMadani(num) ? 'مدنية' : 'مكية';
        }
        if (existingSurah['versesCount'] == null) {
          existingSurah['versesCount'] = (existingSurah['verses'] as List?)?.length ?? _getSurahVersesCount(num);
        }
        return existingSurah;
      }

      String type = _isMadani(num) ? 'مدنية' : 'مكية';
      return {
        'number': num,
        'name': _getSurahName(num),
        'type': type,
        'versesCount': _getSurahVersesCount(num),
        'verses': _getDefaultVerses(num),
      };
    });

    setState(() {
      _surahs = full;
      _isLoading = false;
    });
    _refreshDownloadedSurahs();
  }

  Future<void> _refreshDownloadedSurahs() async {
    final downloaded = <int>{};
    for (var number = 1; number <= 114; number++) {
      if (await _audioService.isDownloaded(number)) downloaded.add(number);
    }
    if (mounted) {
      setState(() {
        _downloadedSurahs
          ..clear()
          ..addAll(downloaded);
      });
    }
  }

  Future<void> _downloadSurah(int number) async {
    setState(() {
      _downloadingSurahs.add(number);
      _downloadProgress[number] = 0;
    });
    try {
      await _audioService.downloadSurah(number, onProgress: (value) {
        if (mounted) setState(() => _downloadProgress[number] = value);
      });
      if (mounted) {
        setState(() {
          _downloadedSurahs.add(number);
          _downloadingSurahs.remove(number);
          _downloadProgress.remove(number);
        });
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تم تنزيل سورة ${_getSurahName(number)} للاستماع دون إنترنت.')));
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _downloadingSurahs.remove(number);
          _downloadProgress.remove(number);
        });
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر تنزيل السورة: $error')));
      }
    }
  }

  Future<void> _deleteSurahAudio(int number) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('حذف التنزيل؟'),
        content: Text('سيُحذف ملف سورة ${_getSurahName(number)} من الجهاز.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('حذف')),
        ],
      ),
    );
    if (confirmed != true) return;
    await _audioService.deleteSurah(number);
    if (mounted) setState(() => _downloadedSurahs.remove(number));
  }

  bool _isMadani(int num) {
    const madaniNums = [2, 3, 4, 5, 8, 9, 22, 24, 33, 47, 48, 49, 57, 58, 59, 60, 61, 62, 63, 64, 65, 66, 76, 98, 110];
    return madaniNums.contains(num);
  }

  String _getSurahName(int num) {
    const names = [
      "الفاتحة", "البقرة", "آل عمران", "النساء", "المائدة", "الأنعام", "الأعراف", "الأنفال", "التوبة", "يونس",
      "هود", "يوسف", "الرعد", "إبراهيم", "الحجر", "النحل", "الإسراء", "الكهف", "مريم", "طه",
      "الأنبياء", "الحج", "المؤمنون", "النور", "الفرقان", "الشعراء", "النمل", "القصص", "العنكبوت", "الروم",
      "لقمان", "السجدة", "الأحزاب", "سبأ", "فاطر", "يس", "الصافات", "ص", "الزمر", "غافر",
      "فصلت", "الشورى", "الزخرف", "الدخان", "الجاثية", "الأحقاف", "محمد", "الفتح", "الحجرات", "ق",
      "الذاريات", "الطور", "النجم", "القمر", "الرحمن", "الواقعة", "الحديد", "المجادلة", "الحشر", "الممتحنة",
      "الصف", "الجمعة", "المنافقون", "التغابن", "الطلاق", "التحريم", "الملك", "القلم", "الحاقة", "المعارج",
      "نوح", "الجن", "المزمل", "المدثر", "القيامة", "الإنسان", "المرسلات", "النبأ", "النازعات", "عبس",
      "التكوير", "الانفطار", "المطففين", "الانشقاق", "البروج", "الطارق", "الأعلى", "الغاشية", "الفجر", "البلد",
      "الشمس", "الليل", "الضحى", "الشرح", "التين", "العلق", "القدر", "البينة", "الزلزلة", "العاديات",
      "القارعة", "التكاثر", "العصر", "الهمزة", "الفيل", "قريش", "الماعون", "الكوثر", "الكافرون", "النصر",
      "المسد", "الإخلاص", "الفلق", "الناس"
    ];
    if (num >= 1 && num <= names.length) return names[num - 1];
    return "سورة $num";
  }

  int _getSurahVersesCount(int num) {
    const counts = [
      7, 286, 200, 176, 120, 165, 206, 75, 129, 109,
      123, 111, 43, 52, 99, 128, 111, 110, 98, 135,
      112, 78, 118, 64, 77, 227, 93, 88, 69, 60,
      34, 30, 73, 54, 45, 83, 182, 88, 75, 85,
      54, 53, 89, 59, 37, 35, 38, 29, 18, 45,
      60, 49, 62, 55, 78, 96, 29, 22, 24, 13,
      14, 11, 11, 18, 12, 12, 30, 52, 52, 44,
      28, 28, 20, 56, 40, 31, 50, 40, 46, 42,
      29, 19, 36, 25, 22, 17, 19, 26, 30, 20,
      15, 21, 11, 8, 8, 19, 5, 8, 8, 11,
      11, 8, 3, 9, 5, 4, 7, 3, 6, 3,
      5, 4, 5, 6
    ];
    if (num >= 1 && num <= counts.length) return counts[num - 1];
    return 10;
  }

  List<Map<String, dynamic>> _getDefaultVerses(int num) {
    int count = _getSurahVersesCount(num);
    return List.generate(count, (i) {
      int vNum = i + 1;
      if (num == 1) {
        const fatiha = [
          "بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ",
          "الْحَمْدُ لِلَّهِ رَبِّ الْعَالَمِينَ",
          "الرَّحْمَٰنِ الرَّحِيمِ",
          "مَالِكِ يَوْمِ الدِّينِ",
          "إِيَّاكَ نَعْبُدُ وَإِيَّاكَ نَسْتَعِينُ",
          "اهْدِنَا الصِّرَاطَ الْمُسْتَقِيمَ",
          "صِرَاطَ الَّذِينَ أَنْعَمْتَ عَلَيْهِمْ غَيْرِ الْمَغْضُوبِ عَلَيْهِمْ وَلَا الضَّالِّينَ"
        ];
        return {'number': vNum, 'text': fatiha[i % fatiha.length]};
      }
      return {'number': vNum, 'text': 'آية رقم $vNum من سورة ${_getSurahName(num)} المباركة (بسم الله الرحمن الرحيم)'};
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    final filtered = _surahs.where((s) {
      final name = s['name']?.toString() ?? '';
      final numStr = s['number']?.toString() ?? '';
      final type = s['type']?.toString() ?? 'مكية';
      
      bool matchesSearch = name.contains(_searchQuery) || numStr == _searchQuery || _searchQuery.isEmpty;
      bool matchesType = _filterType == 'الكل' || type == _filterType;
      return matchesSearch && matchesType;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('القرآن الكريم'),
        actions: [
          if (_lastReadSurah != null)
            IconButton(
              icon: const Icon(Icons.bookmark),
              tooltip: 'متابعة آخر موضع قراءة',
              onPressed: () {
                final surah = _surahs.firstWhere((s) => s['number'] == _lastReadSurah, orElse: () => _surahs.first);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => QuranReaderScreen(surah: surah, initialVerse: _lastReadVerse ?? 1, allSurahs: _surahs),
                  ),
                ).then((_) => _loadLastRead());
              },
            ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    decoration: const InputDecoration(
                      hintText: 'ابحث باسم السورة أو رقمها...',
                      prefixIcon: Icon(Icons.search),
                      border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
                      isDense: true,
                    ),
                    onChanged: (val) => setState(() => _searchQuery = val.trim()),
                  ),
                ),
                const SizedBox(width: 8),
                DropdownButton<String>(
                  value: _filterType,
                  items: const [
                    DropdownMenuItem(value: 'الكل', child: Text('الكل')),
                    DropdownMenuItem(value: 'مكية', child: Text('مكية')),
                    DropdownMenuItem(value: 'مدنية', child: Text('مدنية')),
                  ],
                  onChanged: (val) {
                    if (val != null) setState(() => _filterType = val);
                  },
                ),
              ],
            ),
          ),
          if (_lastReadSurah != null)
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primaryContainer.withOpacity(0.4),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  const Icon(Icons.bookmark, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'آخر موضع: سورة ${_getSurahName(_lastReadSurah!)} - الآية $_lastReadVerse',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      final surah = _surahs.firstWhere((s) => s['number'] == _lastReadSurah, orElse: () => _surahs.first);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => QuranReaderScreen(surah: surah, initialVerse: _lastReadVerse ?? 1, allSurahs: _surahs),
                        ),
                      ).then((_) => _loadLastRead());
                    },
                    child: const Text('تابع القراءة'),
                  ),
                ],
              ),
            ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              itemCount: filtered.length,
              itemBuilder: (context, index) {
                final surah = filtered[index];
                final int num = surah['number'] as int;
                final name = surah['name'];
                final type = surah['type'];
                final vCount = surah['versesCount'] ?? (surah['verses'] as List?)?.length ?? 0;

                return Card(
                  margin: const EdgeInsets.symmetric(vertical: 6),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: Theme.of(context).colorScheme.primary,
                      foregroundColor: Colors.white,
                      child: Text('$num'),
                    ),
                    title: Text('سورة $name', style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text('النوع: $type  •  عدد الآيات: $vCount'),
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      if (_downloadingSurahs.contains(num))
                        SizedBox(
                          width: 30,
                          height: 30,
                          child: CircularProgressIndicator(value: (_downloadProgress[num] ?? 0) > 0 ? _downloadProgress[num] : null, strokeWidth: 3),
                        )
                      else if (_downloadedSurahs.contains(num))
                        IconButton(
                          tooltip: 'تم التحميل — اضغط للحذف',
                          onPressed: () => _deleteSurahAudio(num),
                          icon: const Icon(Icons.download_done, color: Colors.green),
                        )
                      else
                        IconButton(
                          tooltip: 'تحميل السورة للاستماع دون إنترنت',
                          onPressed: () => _downloadSurah(num),
                          icon: const Icon(Icons.download),
                        ),
                      const Icon(Icons.arrow_forward_ios, size: 16),
                    ]),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => QuranReaderScreen(surah: surah, allSurahs: _surahs),
                        ),
                      ).then((_) => _loadLastRead());
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
