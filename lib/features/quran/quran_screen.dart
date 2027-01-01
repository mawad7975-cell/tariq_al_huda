import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'quran_audio_service.dart';
import 'quran_reader_screen.dart';

String surahName(int num) {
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
    final raw = await rootBundle.loadString('assets/quran.json');
    final data = json.decode(raw) as List;
    final full = List.generate(data.length, (i) {
      final verses = data[i]['v'] as List;
      return <String, dynamic>{
        'number': i + 1,
        'name': _getSurahName(i + 1),
        'type': data[i]['t'],
        'versesCount': verses.length,
        'verses': [for (var v = 0; v < verses.length; v++) {'number': v + 1, 'text': verses[v]}],
      };
    });
    if (!mounted) return;
    setState(() {
      _surahs = full;
      _isLoading = false;
    });
    _refreshDownloadedSurahs();
  }

  Future<void> _refreshDownloadedSurahs() async {
    await _audioService.loadSelected();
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
          IconButton(
            tooltip: 'تحميل المصحف كاملاً',
            icon: const Icon(Icons.download_for_offline),
            onPressed: _downloadAll,
          ),
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('حذف')),
        ],
      ),
    );
    if (confirmed != true) return;
    await _audioService.deleteSurah(number);
    if (mounted) setState(() => _downloadedSurahs.remove(number));
  }

  Future<void> _downloadAll() async {
    await _audioService.loadSelected();
    final reciter = _audioService.selected;
    if (!mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('تحميل المصحف كاملاً'),
        content: Text('بصوت ${reciter.name}.\nالحجم كبير (قد يتجاوز 1 جيجا)، فاستخدم الواي فاي واترك التطبيق مفتوحاً. السور المحمّلة لا تُحمّل مرة أخرى.\nلتغيير القارئ افتح أي سورة واختره.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('تحميل')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    var cancelled = false;
    var failed = 0;
    final done = ValueNotifier<int>(0);
    final navigator = Navigator.of(context, rootNavigator: true);
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => PopScope(
        canPop: false,
        child: AlertDialog(
          title: const Text('جارٍ تحميل المصحف'),
          content: ValueListenableBuilder<int>(
            valueListenable: done,
            builder: (context, value, _) => Column(mainAxisSize: MainAxisSize.min, children: [
              LinearProgressIndicator(value: value / 114),
              Text('$value من 114 سورة'),
            ]),
          ),
          actions: [TextButton(onPressed: () => cancelled = true, child: const Text('إيقاف بعد السورة الحالية'))],
        ),
      ),
    );
    for (var number = 1; number <= 114 && !cancelled && mounted; number++) {
      try {
        if (reciter.has(number) && !await _audioService.isDownloaded(number)) {
          await _audioService.downloadSurah(number);
        }
      } catch (_) {
        failed++;
      }
      done.value = number;
    }
    navigator.pop();
    await _refreshDownloadedSurahs();
    if (mounted && failed > 0) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر تحميل $failed سورة، اضغط تحميل مرة أخرى لإكمالها.')));
    }
  }

  String _getSurahName(int num) => surahName(num);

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
                ).then((_) {
                  _loadLastRead();
                  _refreshDownloadedSurahs();
                });
              },
            ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _isLoading ? null : _downloadAll,
                icon: const Icon(Icons.download_for_offline),
                label: const Text('تحميل القرآن كله مرة واحدة'),
              ),
            ),
          ),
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
                      ).then((_) {
                  _loadLastRead();
                  _refreshDownloadedSurahs();
                });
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
                      ).then((_) {
                  _loadLastRead();
                  _refreshDownloadedSurahs();
                });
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
