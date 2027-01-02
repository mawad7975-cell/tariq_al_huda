import 'dart:convert';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../quran/quran_screen.dart' show surahName;
import 'hadith_book_names.dart';

// Pinned commits, so downloaded texts never change without a review.
const _hadith = 'https://raw.githubusercontent.com/fawazahmed0/hadith-api/df57907be35291c91ad6a6691180e22ca9920784/editions';
const _tafsir = 'https://raw.githubusercontent.com/spa5k/tafsir_api/3dc9adbd08e899343a55ae1883fb32dc6fa2e480/tafsir/ar-tafsir-muyassar';
const _reciters = {
  'Alafasy_128kbps': 'مشاري العفاسي',
  'Husary_128kbps': 'محمود خليل الحصري',
  'Abdul_Basit_Murattal_192kbps': 'عبد الباسط عبد الصمد',
  'Minshawy_Murattal_128kbps': 'محمد صديق المنشاوي',
  'MaherAlMuaiqly128kbps': 'ماهر المعيقلي',
};
String _reciterId = 'Alafasy_128kbps';

Future<void> _loadReciter() async =>
    _reciterId = (await SharedPreferences.getInstance()).getString('ruqya_reciter') ?? _reciterId;

/// Saved or downloaded ayah for the chosen reciter, falling back to Alafasy.
Future<File> _ayahFile(int s, int a) async {
  final name = _ayahName(s, a);
  final id = _reciterId;
  try {
    return await _fetch('https://everyayah.com/data/$id/$name', '${id}_$name');
  } catch (_) {
    return _fetch('https://everyayah.com/data/Alafasy_128kbps/$name', 'Alafasy_128kbps_$name');
  }
}

Future<void> _downloadRanges(List<List<int>> ranges) async {
  await _loadReciter();
  for (final r in ranges) {
    for (var a = r[1]; a <= r[2]; a++) {
      await _ayahFile(r[0], a);
    }
  }
}

// [surah, first ayah, last ayah]
const _ruqya = <String, List<List<int>>>{
  'رقية عامة': [[1, 1, 7], [2, 255, 255], [2, 285, 286], [112, 1, 4], [113, 1, 5], [114, 1, 6]],
  'رقية العين': [[1, 1, 7], [68, 51, 52], [113, 1, 5], [114, 1, 6]],
  'رقية الحسد': [[2, 109, 109], [4, 54, 54], [113, 1, 5]],
  'رقية السحر': [[7, 117, 122], [10, 81, 82], [20, 69, 69]],
  'رقية المرض (آيات الشفاء)': [[9, 14, 14], [10, 57, 57], [16, 69, 69], [17, 82, 82], [26, 80, 80], [41, 44, 44]],
  'التعب والهم والضيق': [[13, 28, 28], [94, 1, 8], [9, 129, 129], [21, 87, 87]],
  'الوسوسة': [[7, 200, 200], [23, 97, 98], [114, 1, 6]],
};
const _isra = <String, List<List<int>>>{
  'الإسراء': [[17, 1, 1]],
  'المعراج': [[53, 1, 18]],
};

Future<File> _local(String name) async =>
    File('${(await getApplicationDocumentsDirectory()).path}/books_$name');

Future<bool> _existsLocal(String name) async => (await _local(name)).exists();

/// Returns the saved copy, downloading it first if needed.
Future<File> _fetch(String url, String name) async {
  final file = await _local(name);
  if (await file.exists()) return file;
  final response = await http.get(Uri.parse(url)).timeout(const Duration(minutes: 3));
  if (response.statusCode != 200) throw StateError('${response.statusCode}');
  final part = await File('${file.path}.part').writeAsBytes(response.bodyBytes);
  return await part.rename(file.path);
}

Future<dynamic> _json(String url, String name) async =>
    compute(jsonDecode, await (await _fetch(url, name)).readAsString());

String _ayahName(int s, int a) => '${s.toString().padLeft(3, '0')}${a.toString().padLeft(3, '0')}.mp3';

void _open(BuildContext context, Widget screen) =>
    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => screen));

Future<void> _guard(BuildContext context, Future<void> Function() task) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    messenger.showSnackBar(const SnackBar(content: Text('جارٍ التحميل…')));
    await task();
    messenger.showSnackBar(const SnackBar(content: Text('تم التحميل')));
  } catch (error) {
    messenger.showSnackBar(SnackBar(content: Text('تعذر التحميل: $error')));
  }
}

Future<void> _downloadHadith(String id) => _fetch('$_hadith/ara-$id.min.json', '$id.json');

Future<void> _downloadTafsir({void Function(int done, int total)? onProgress, bool Function()? isCancelled}) async {
  for (var s = 1; s <= 114; s++) {
    if (isCancelled?.call() ?? false) break;
    await _fetch('$_tafsir/$s.json', 'tafsir_$s.json');
    onProgress?.call(s, 114);
  }
}

Future<void> _downloadRuqya() => _downloadRanges([for (final g in _ruqya.values) ...g]);

Future<void> _downloadIsra() async {
  await _downloadRanges([for (final g in _isra.values) ...g]);
  for (final n in [17, 53]) {
    await _fetch('$_tafsir/$n.json', 'tafsir_$n.json');
  }
}

// OpenITI corpus (CC BY-NC-SA 4.0): free use only, with attribution.
const _openiti = 'https://raw.githubusercontent.com/OpenITI';

class Classic {
  const Classic(this.title, this.file, this.path, [this.filter]);
  final String title, file, path;
  final String? filter;
}

const _siyar = '0750AH/12acbc9009a8406beef1cfd5f92ce8027f3fb142/data/0748Dhahabi/0748Dhahabi.SiyarAclamNubala/0748Dhahabi.SiyarAclamNubala.Shamela0010906-ara1.mARkdown';
const _classics = [
  Classic('قصص الأنبياء لابن كثير (قراءة)', 'qisas.txt', '0775AH/6abbc68e11b268171fdcd86b571ee6e262edce4c/data/0774IbnKathir/0774IbnKathir.QisasAnbiya/0774IbnKathir.QisasAnbiya.Shamela0000932-ara1'),
  Classic('قصص الصحابة والأعلام (سير أعلام النبلاء للذهبي)', 'siyar.txt', _siyar, r'^\d+ - '),
  Classic('زوجات الرسول ﷺ (من سير أعلام النبلاء)', 'siyar.txt', _siyar, r'^\d+ - (?!.*مول)[^(]*أم المؤمنين'),
  Classic('البداية والنهاية لابن كثير', 'bidaya.txt', '0775AH/6abbc68e11b268171fdcd86b571ee6e262edce4c/data/0774IbnKathir/0774IbnKathir.Bidaya/0774IbnKathir.Bidaya.Shamela0004445-ara1.completed'),
  Classic('المذاهب: بداية المجتهد لابن رشد', 'mujtahid.txt', '0600AH/04b9bfef72b663b2acd33b52e7e0180b5db63bc0/data/0595IbnRushdHafid/0595IbnRushdHafid.BidayatMujtahid/0595IbnRushdHafid.BidayatMujtahid.Shamela0021739-ara1'),
  Classic('مناسك الحج لابن تيمية', 'manasik.txt', '0750AH/12acbc9009a8406beef1cfd5f92ce8027f3fb142/data/0728IbnTaymiyya/0728IbnTaymiyya.ManasikHajj/0728IbnTaymiyya.ManasikHajj.Sham19Y0147665-ara1'),
];

Future<void> _downloadClassic(Classic c) => _fetch('$_openiti/${c.path}', c.file);

/// Splits an OpenITI file into [heading, paragraph, paragraph...] lists.
List<List<String>> _parse(String raw) {
  final noise = RegExp(r'PageV\w+P\d+|\bms\d+\b|%~%|\bCHECK\b');
  final chapters = <List<String>>[];
  var chapter = <String>['المقدمة'];
  for (var line in raw.split('#META#Header#End#').last.split('\n')) {
    line = line.replaceAll(noise, '').trim();
    if (line.startsWith('###')) {
      if (chapter.length > 1) chapters.add(chapter);
      chapter = [line.replaceFirst(RegExp(r'^###\s*[|$]*\s*'), '')];
    } else if (line.startsWith('~~') && chapter.length > 1) {
      chapter.last = '${chapter.last} ${line.substring(2)}';
    } else {
      final text = line.replaceFirst(RegExp(r'^(#|~~)\s*'), '');
      if (text.isNotEmpty) chapter.add(text);
    }
  }
  if (chapter.length > 1) chapters.add(chapter);
  return chapters;
}

class ClassicScreen extends StatefulWidget {
  const ClassicScreen(this.book, {super.key});
  final Classic book;

  @override
  State<ClassicScreen> createState() => _ClassicScreenState();
}

class _ClassicScreenState extends State<ClassicScreen> {
  late final Future<List<List<String>>> _chapters = _load();
  String _query = '';

  Future<List<List<String>>> _load() async {
    final book = widget.book;
    final cacheFile = await _local('index_${book.file}.json');
    List<List<String>> all;
    if (await cacheFile.exists()) {
      final decoded = await compute(jsonDecode, await cacheFile.readAsString()) as List;
      all = [for (final c in decoded) (c as List).cast<String>()];
    } else {
      final file = await _fetch('$_openiti/${book.path}', book.file);
      all = await compute(_parse, await file.readAsString());
      await cacheFile.writeAsString(jsonEncode(all));
    }
    final filter = book.filter;
    return filter == null ? all : all.where((c) => RegExp(filter).hasMatch(c.first)).toList();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.book.title)),
        body: FutureBuilder<List<List<String>>>(
          future: _chapters,
          builder: (context, snapshot) {
            if (snapshot.hasError) return Center(child: Text('تعذر التحميل: ${snapshot.error}'));
            if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
            final shown = snapshot.data!.where((c) => c.first.contains(_query)).toList();
            return Column(children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: TextField(
                  decoration: const InputDecoration(labelText: 'ابحث في العناوين', prefixIcon: Icon(Icons.search), isDense: true),
                  onChanged: (v) => setState(() => _query = v.trim()),
                ),
              ),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  itemCount: shown.length,
                  itemBuilder: (context, i) => Card(
                    child: ListTile(
                      title: Text(shown[i].first),
                      subtitle: Text('${shown[i].length - 1} فقرة'),
                      trailing: const Icon(Icons.chevron_left),
                      onTap: () => _open(
                        context,
                        ReadScreen(shown[i].first, shown[i].sublist(1), storageKey: 'classic_${widget.book.file}_$i'),
                      ),
                    ),
                  ),
                ),
              ),
              const Padding(
                padding: EdgeInsets.all(6),
                child: Text('المصدر: مشروع OpenITI (CC BY-NC-SA 4.0)', style: TextStyle(fontSize: 12)),
              ),
            ]);
          },
        ),
      );
}

class BooksScreen extends StatefulWidget {
  const BooksScreen({super.key});

  @override
  State<BooksScreen> createState() => _BooksScreenState();
}

class _BooksScreenState extends State<BooksScreen> {
  final Map<String, bool> _offline = {};
  final Set<String> _busy = {};

  @override
  void initState() {
    super.initState();
    _refreshStatus();
  }

  Future<void> _refreshStatus() async {
    final map = <String, bool>{
      'bukhari': await _existsLocal('bukhari.json'),
      'muslim': await _existsLocal('muslim.json'),
      'tafsir': await _existsLocal('tafsir_114.json'),
      for (final c in _classics) c.file: await _existsLocal(c.file),
    };
    if (mounted) setState(() => _offline..clear()..addAll(map));
  }

  Future<void> _downloadItem(String key, Future<void> Function() task) async {
    if (_busy.contains(key)) return;
    setState(() => _busy.add(key));
    await _guard(context, task);
    await _refreshStatus();
    if (mounted) setState(() => _busy.remove(key));
  }

  Future<void> _downloadTafsirDialog() async {
    var cancelled = false;
    final done = ValueNotifier<int>(0);
    final navigator = Navigator.of(context, rootNavigator: true);
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PopScope(
        canPop: false,
        child: AlertDialog(
          title: const Text('تحميل التفسير الميسر'),
          content: ValueListenableBuilder<int>(
            valueListenable: done,
            builder: (_, val, __) => Column(mainAxisSize: MainAxisSize.min, children: [
              LinearProgressIndicator(value: val / 114),
              const SizedBox(height: 8),
              Text('$val من 114 سورة'),
            ]),
          ),
          actions: [TextButton(onPressed: () => cancelled = true, child: const Text('إيقاف'))],
        ),
      ),
    );
    try {
      await _downloadTafsir(onProgress: (d, _) => done.value = d, isCancelled: () => cancelled);
    } finally {
      navigator.pop();
      await _refreshStatus();
    }
  }

  Widget _tile(String key, IconData icon, String title, String subtitle, Widget screen, Future<void> Function() download) {
    final isSaved = _offline[key] == true;
    final isBusy = _busy.contains(key);
    return Card(
      child: ListTile(
        leading: Icon(icon, color: Theme.of(context).colorScheme.primary),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(isSaved ? '$subtitle • متاح دون نت' : subtitle),
        onTap: () => _open(context, screen),
        trailing: isBusy
            ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2))
            : IconButton(
                icon: Icon(isSaved ? Icons.offline_pin : Icons.download, color: isSaved ? Colors.green : null),
                onPressed: () => _downloadItem(key, download),
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('الكتب والأقسام')),
        body: ListView(padding: const EdgeInsets.all(12), children: [
          _tile('bukhari', Icons.menu_book, 'صحيح البخاري', 'مرتب بالكتب والأبواب العربية', const HadithScreen('bukhari', 'صحيح البخاري'), () => _downloadHadith('bukhari')),
          _tile('muslim', Icons.menu_book, 'صحيح مسلم', 'مرتب بالكتب والأبواب العربية', const HadithScreen('muslim', 'صحيح مسلم'), () => _downloadHadith('muslim')),
          _tile('tafsir', Icons.import_contacts, 'التفسير الميسر', 'تفسير السور بأسمائها العربية', const TafsirScreen(), _downloadTafsirDialog),
          _tile('ruqya', Icons.shield_outlined, 'الرقية الشرعية', 'تصنيفات الرقية مع اختيار القارئ', const AyatList('الرقية الشرعية', _ruqya), _downloadRuqya),
          _tile('isra', Icons.nights_stay_outlined, 'الإسراء والمعراج (من القرآن)', 'آيات الإسراء والمعراج والتفسير', const AyatList('الإسراء والمعراج', _isra), _downloadIsra),
          for (final c in _classics) _tile(c.file, Icons.history_edu, c.title, 'كتاب تراثي مفهرس', ClassicScreen(c), () => _downloadClassic(c)),
          const SizedBox(height: 8),
          FilledButton.icon(
            icon: const Icon(Icons.download_for_offline),
            label: const Text('تحميل كل الأقسام'),
            onPressed: () => _guard(context, () async {
              await _downloadHadith('bukhari');
              await _downloadHadith('muslim');
              await _downloadTafsir();
              await _downloadRuqya();
              await _downloadIsra();
              for (final c in _classics) {
                await _downloadClassic(c);
              }
              await _refreshStatus();
            }),
          ),
        ]),
      );
}

class AyatList extends StatelessWidget {
  const AyatList(this.title, this.groups, {super.key});
  final String title;
  final Map<String, List<List<int>>> groups;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(title)),
        body: ListView(padding: const EdgeInsets.all(12), children: [
          for (final e in groups.entries)
            Card(
              child: ListTile(
                leading: Icon(Icons.graphic_eq, color: Theme.of(context).colorScheme.primary),
                title: Text(e.key),
                onTap: () => _open(context, AyatScreen(e.key, e.value, tafsir: title.startsWith('الإسراء'))),
                trailing: IconButton(
                    icon: const Icon(Icons.download), onPressed: () => _guard(context, () => _downloadRanges(e.value))),
              ),
            ),
        ]),
      );
}

class AyatScreen extends StatefulWidget {
  const AyatScreen(this.title, this.ranges, {this.tafsir = false, super.key});
  final bool tafsir;
  final String title;
  final List<List<int>> ranges;

  @override
  State<AyatScreen> createState() => _AyatScreenState();
}

class _AyatScreenState extends State<AyatScreen> {
  final _player = AudioPlayer();
  late final Future<String> _quran = rootBundle.loadString('assets/quran.json');
  int _run = 0;
  int? _playingIdx;

  @override
  void initState() {
    super.initState();
    _loadReciter().then((_) {
      if (mounted) setState(() {});
    });
  }

  Future<String> _explain(int s, int a) async {
    final data = await _json('$_tafsir/$s.json', 'tafsir_$s.json') as List;
    return data.firstWhere((x) => x['ayah'] == a)['text'] as String;
  }

  Future<void> _play(List<List<int>> ayat, {int startIdx = 0}) async {
    final run = ++_run;
    try {
      for (var i = startIdx; i < ayat.length; i++) {
        if (run != _run || !mounted) return;
        setState(() => _playingIdx = i);
        final a = ayat[i];
        final file = await _ayahFile(a[0], a[1]);
        if (run != _run || !mounted) return;
        final finished = _player.onPlayerComplete.first;
        await _player.play(DeviceFileSource(file.path));
        await finished;
      }
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر التشغيل: $error')));
    } finally {
      if (mounted && run == _run) setState(() => _playingIdx = null);
    }
  }

  @override
  void dispose() {
    _run++;
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ayat = [
      for (final r in widget.ranges)
        for (var a = r[1]; a <= r[2]; a++) [r[0], a],
    ];
    return Scaffold(
      appBar: AppBar(title: Text(widget.title), actions: [
        PopupMenuButton<String>(
          icon: const Icon(Icons.record_voice_over),
          initialValue: _reciterId,
          onSelected: (id) async {
            _run++;
            await _player.stop();
            await (await SharedPreferences.getInstance()).setString('ruqya_reciter', id);
            if (mounted) {
              setState(() {
                _reciterId = id;
                _playingIdx = null;
              });
            }
          },
          itemBuilder: (_) => [for (final r in _reciters.entries) PopupMenuItem(value: r.key, child: Text(r.value))],
        ),
        IconButton(icon: const Icon(Icons.play_arrow), onPressed: () => _play(ayat)),
        IconButton(
            icon: const Icon(Icons.stop),
            onPressed: () {
              _run++;
              _player.stop();
              setState(() => _playingIdx = null);
            }),
      ]),
      body: FutureBuilder<String>(
        future: _quran,
        builder: (context, snapshot) {
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          final quran = jsonDecode(snapshot.data!) as List;
          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: ayat.length,
            itemBuilder: (context, i) => Card(
              color: _playingIdx == i ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.12) : null,
              child: ListTile(
                title: Text((quran[ayat[i][0] - 1]['v'] as List)[ayat[i][1] - 1] as String,
                    textDirection: TextDirection.rtl, style: const TextStyle(fontFamily: 'AmiriQuran', fontSize: 24)),
                subtitle: widget.tafsir
                    ? FutureBuilder<String>(
                        future: _explain(ayat[i][0], ayat[i][1]),
                        builder: (_, t) => Text('التفسير الميسر: ${t.data ?? '…'}'),
                      )
                    : Text('سورة ${surahName(ayat[i][0])} - آية ${ayat[i][1]}'),
                onTap: () => _play([ayat[i]]),
              ),
            ),
          );
        },
      ),
    );
  }
}

class HadithScreen extends StatefulWidget {
  const HadithScreen(this.id, this.title, {super.key});
  final String id, title;

  @override
  State<HadithScreen> createState() => _HadithScreenState();
}

class _HadithScreenState extends State<HadithScreen> {
  late final Future<Map<int, List<String>>> _booksFuture = _loadBooks();
  String _query = '';

  Future<Map<int, List<String>>> _loadBooks() async {
    final indexFile = await _local('hadith_index_${widget.id}.json');
    if (await indexFile.exists()) {
      final decoded = await compute(jsonDecode, await indexFile.readAsString()) as Map<String, dynamic>;
      return {
        for (final e in decoded.entries) int.parse(e.key): (e.value as List).cast<String>(),
      };
    }
    final data = await _json('$_hadith/ara-${widget.id}.min.json', '${widget.id}.json');
    final all = data['hadiths'] as List;
    final books = <int, List<String>>{};
    for (final h in all) {
      final text = h['text'] as String;
      if (text.isEmpty) continue;
      books.putIfAbsent((h['reference']['book'] as num).toInt(), () => []).add(text);
    }
    await indexFile.writeAsString(jsonEncode({for (final e in books.entries) '${e.key}': e.value}));
    return books;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.title)),
        body: FutureBuilder<Map<int, List<String>>>(
          future: _booksFuture,
          builder: (context, snapshot) {
            if (snapshot.hasError) return Center(child: Text('تعذر التحميل: ${snapshot.error}'));
            if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
            final books = snapshot.data!;
            final keys = books.keys.toList()..sort();
            final filtered = keys.where((k) {
              if (_query.isEmpty) return true;
              final name = hadithBookTitle(widget.id, k);
              return name.contains(_query) || '$k'.contains(_query);
            }).toList();
            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: TextField(
                    decoration: const InputDecoration(
                      labelText: 'ابحث باسم الكتاب أو رقمه',
                      prefixIcon: Icon(Icons.search),
                      isDense: true,
                    ),
                    onChanged: (v) => setState(() => _query = v.trim()),
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    itemCount: filtered.length,
                    itemBuilder: (context, i) {
                      final k = filtered[i];
                      final name = hadithBookTitle(widget.id, k);
                      return Card(
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: Theme.of(context).colorScheme.primary.withValues(alpha: 0.12),
                            child: Text('$k', style: TextStyle(color: Theme.of(context).colorScheme.primary, fontSize: 13)),
                          ),
                          title: Text(name),
                          subtitle: Text('${books[k]!.length} حديث'),
                          trailing: const Icon(Icons.chevron_left),
                          onTap: () => _open(
                            context,
                            ReadScreen('${widget.title} — $name', books[k]!, storageKey: 'hadith_${widget.id}_$k'),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            );
          },
        ),
      );
}

class TafsirScreen extends StatefulWidget {
  const TafsirScreen({super.key});

  @override
  State<TafsirScreen> createState() => _TafsirScreenState();
}

class _TafsirScreenState extends State<TafsirScreen> {
  String _query = '';
  final Set<int> _saved = {};

  @override
  void initState() {
    super.initState();
    _checkSaved();
  }

  Future<void> _checkSaved() async {
    final found = <int>{};
    for (var i = 1; i <= 114; i++) {
      if (await _existsLocal('tafsir_$i.json')) found.add(i);
    }
    if (mounted) setState(() => _saved..clear()..addAll(found));
  }

  @override
  Widget build(BuildContext context) {
    final surahs = [
      for (var i = 1; i <= 114; i++)
        if (_query.isEmpty || surahName(i).contains(_query) || '$i' == _query) i,
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('التفسير الميسر')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              decoration: const InputDecoration(labelText: 'ابحث باسم السورة', prefixIcon: Icon(Icons.search), isDense: true),
              onChanged: (v) => setState(() => _query = v.trim()),
            ),
          ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              itemCount: surahs.length,
              itemBuilder: (context, idx) {
                final num = surahs[idx];
                final name = surahName(num);
                final isSaved = _saved.contains(num);
                return Card(
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: Theme.of(context).colorScheme.primary.withValues(alpha: 0.12),
                      child: Text('$num', style: TextStyle(color: Theme.of(context).colorScheme.primary, fontSize: 13)),
                    ),
                    title: Text('سورة $name'),
                    subtitle: Text(isSaved ? 'متاح دون إنترنت' : 'اضغط للتحميل والقراءة'),
                    trailing: Icon(isSaved ? Icons.offline_pin : Icons.chevron_left, color: isSaved ? Colors.green : null),
                    onTap: () => _guard(context, () async {
                      final navigator = Navigator.of(context);
                      final data = await _json('$_tafsir/$num.json', 'tafsir_$num.json') as List;
                      if (mounted) setState(() => _saved.add(num));
                      navigator.push(MaterialPageRoute<void>(
                          builder: (_) => ReadScreen(
                                'تفسير سورة $name',
                                [for (final a in data) 'الآية ${a['ayah']}: ${a['text']}'],
                                storageKey: 'tafsir_$num',
                              )));
                    }),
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

class ReadScreen extends StatefulWidget {
  const ReadScreen(this.title, this.items, {this.storageKey, super.key});
  final String title;
  final List<String> items;
  final String? storageKey;

  @override
  State<ReadScreen> createState() => _ReadScreenState();
}

class _ReadScreenState extends State<ReadScreen> {
  final _tts = FlutterTts();
  final _scrollController = ScrollController();
  int _run = 0;
  int? _speakingIndex;
  bool _playingAll = false;
  double _fontSize = 17;

  @override
  void initState() {
    super.initState();
    _restoreScroll();
  }

  Future<void> _restoreScroll() async {
    if (widget.storageKey == null) return;
    final prefs = await SharedPreferences.getInstance();
    final offset = prefs.getDouble('read_pos_${widget.storageKey}');
    if (offset != null && offset > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scrollController.hasClients) {
          _scrollController.jumpTo(offset.clamp(0.0, _scrollController.position.maxScrollExtent));
        }
      });
    }
  }

  Future<void> _saveScroll() async {
    if (widget.storageKey == null || !_scrollController.hasClients) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('read_pos_${widget.storageKey}', _scrollController.offset);
  }

  Future<void> _speak(int startIndex, {bool continuous = false}) async {
    final run = ++_run;
    await _tts.stop();
    await _tts.setLanguage('ar');
    await _tts.awaitSpeakCompletion(true);
    setState(() => _playingAll = continuous);

    for (var idx = startIndex; idx < widget.items.length && run == _run; idx++) {
      if (!mounted) return;
      setState(() => _speakingIndex = idx);
      final words = widget.items[idx].split(' ');
      for (var i = 0; i < words.length && run == _run; i += 60) {
        await _tts.speak(words.skip(i).take(60).join(' '));
      }
      if (!continuous) break;
    }
    if (mounted && run == _run) {
      setState(() {
        _speakingIndex = null;
        _playingAll = false;
      });
    }
  }

  Future<void> _stopSpeech() async {
    _run++;
    await _tts.stop();
    if (mounted) {
      setState(() {
        _speakingIndex = null;
        _playingAll = false;
      });
    }
  }

  @override
  void dispose() {
    _saveScroll();
    _run++;
    _tts.stop();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(widget.title), actions: [
        IconButton(
          tooltip: 'تكبير الخط',
          icon: const Icon(Icons.text_increase),
          onPressed: () => setState(() => _fontSize = (_fontSize < 26) ? _fontSize + 2 : _fontSize),
        ),
        IconButton(
          tooltip: 'تصغير الخط',
          icon: const Icon(Icons.text_decrease),
          onPressed: () => setState(() => _fontSize = (_fontSize > 13) ? _fontSize - 2 : _fontSize),
        ),
        IconButton(
          tooltip: _playingAll ? 'إيقاف الاستماع' : 'استماع للمجموعة كلها',
          icon: Icon(_playingAll ? Icons.stop : Icons.playlist_play),
          onPressed: _playingAll ? _stopSpeech : () => _speak(0, continuous: true),
        ),
      ]),
      bottomNavigationBar: const SafeArea(
          child: Padding(
        padding: EdgeInsets.symmetric(vertical: 4),
        child: Text('⚠ النص قيد المراجعة العلمية ولم يُعتمد بعد', textAlign: TextAlign.center, style: TextStyle(fontSize: 12)),
      )),
      body: ListView.builder(
        controller: _scrollController,
        padding: const EdgeInsets.all(12),
        itemCount: widget.items.length,
        itemBuilder: (context, i) {
          final isSpeaking = _speakingIndex == i;
          return Card(
            color: isSpeaking ? scheme.primary.withValues(alpha: 0.12) : null,
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              title: Text(
                widget.items[i],
                textDirection: TextDirection.rtl,
                style: TextStyle(fontSize: _fontSize, height: 1.8),
              ),
              trailing: IconButton(
                icon: Icon(isSpeaking ? Icons.stop : Icons.volume_up),
                onPressed: isSpeaking ? _stopSpeech : () => _speak(i),
              ),
            ),
          );
        },
      ),
    );
  }
}
