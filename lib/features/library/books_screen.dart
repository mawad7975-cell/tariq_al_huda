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

/// Returns the saved copy, downloading it first if needed.
Future<File> _fetch(String url, String name) async {
  final file = await _local(name);
  if (await file.exists()) return file;
  final response = await http.get(Uri.parse(url)).timeout(const Duration(minutes: 3));
  if (response.statusCode != 200) throw StateError('${response.statusCode}');
  final part = await File('${file.path}.part').writeAsBytes(response.bodyBytes);
  return part.rename(file.path);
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

Future<void> _downloadTafsir() async {
  for (var s = 1; s <= 114; s++) {
    await _fetch('$_tafsir/$s.json', 'tafsir_$s.json');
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
    final file = await _fetch('$_openiti/${book.path}', book.file);
    final all = await compute(_parse, await file.readAsString());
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
                  decoration: const InputDecoration(labelText: 'ابحث في العناوين', prefixIcon: Icon(Icons.search)),
                  onChanged: (v) => setState(() => _query = v.trim()),
                ),
              ),
              Expanded(
                child: ListView.builder(
                  itemCount: shown.length,
                  itemBuilder: (context, i) => ListTile(
                    title: Text(shown[i].first),
                    onTap: () => _open(context, ReadScreen(shown[i].first, shown[i].sublist(1))),
                  ),
                ),
              ),
              const Text('المصدر: مشروع OpenITI (CC BY-NC-SA 4.0)'),
            ]);
          },
        ),
      );
}

class BooksScreen extends StatelessWidget {
  const BooksScreen({super.key});

  Widget _tile(BuildContext context, String title, Widget screen, Future<void> Function() download) => Card(
        child: ListTile(
          title: Text(title),
          onTap: () => _open(context, screen),
          trailing: IconButton(icon: const Icon(Icons.download), onPressed: () => _guard(context, download)),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('الكتب والأقسام')),
        body: ListView(padding: const EdgeInsets.all(12), children: [
          _tile(context, 'صحيح البخاري', const HadithScreen('bukhari', 'صحيح البخاري'), () => _downloadHadith('bukhari')),
          _tile(context, 'صحيح مسلم', const HadithScreen('muslim', 'صحيح مسلم'), () => _downloadHadith('muslim')),
          _tile(context, 'التفسير الميسر', const TafsirScreen(), _downloadTafsir),
          _tile(context, 'الرقية الشرعية', const AyatList('الرقية الشرعية', _ruqya), _downloadRuqya),
          _tile(context, 'الإسراء والمعراج (من القرآن)', const AyatList('الإسراء والمعراج', _isra), _downloadIsra),
          for (final c in _classics) _tile(context, c.title, ClassicScreen(c), () => _downloadClassic(c)),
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
        body: ListView(children: [
          for (final e in groups.entries)
            ListTile(
              title: Text(e.key),
              onTap: () => _open(context, AyatScreen(e.key, e.value, tafsir: title.startsWith('الإسراء'))),
              trailing: IconButton(
                  icon: const Icon(Icons.download), onPressed: () => _guard(context, () => _downloadRanges(e.value))),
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

  Future<void> _play(List<List<int>> ayat) async {
    final run = ++_run;
    try {
      for (final a in ayat) {
        if (run != _run || !mounted) return;
        final file = await _ayahFile(a[0], a[1]);
        if (run != _run || !mounted) return;
        final finished = _player.onPlayerComplete.first;
        await _player.play(DeviceFileSource(file.path));
        await finished;
      }
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر التشغيل: $error')));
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
            if (mounted) setState(() => _reciterId = id);
          },
          itemBuilder: (_) => [for (final r in _reciters.entries) PopupMenuItem(value: r.key, child: Text(r.value))],
        ),
        IconButton(icon: const Icon(Icons.play_arrow), onPressed: () => _play(ayat)),
        IconButton(
            icon: const Icon(Icons.stop),
            onPressed: () {
              _run++;
              _player.stop();
            }),
      ]),
      body: FutureBuilder<String>(
        future: _quran,
        builder: (context, snapshot) {
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          final quran = jsonDecode(snapshot.data!) as List;
          return ListView.builder(
            itemCount: ayat.length,
            itemBuilder: (context, i) => ListTile(
              title: Text((quran[ayat[i][0] - 1]['v'] as List)[ayat[i][1] - 1] as String,
                  textDirection: TextDirection.rtl, style: const TextStyle(fontFamily: 'AmiriQuran', fontSize: 24)),
              subtitle: widget.tafsir
                  ? FutureBuilder<String>(
                      future: _explain(ayat[i][0], ayat[i][1]),
                      builder: (_, t) => Text('التفسير الميسر: ${t.data ?? '…'}'),
                    )
                  : Text('سورة ${ayat[i][0]} - آية ${ayat[i][1]}'),
              onTap: () => _play([ayat[i]]),
            ),
          );
        },
      ),
    );
  }
}

class HadithScreen extends StatelessWidget {
  const HadithScreen(this.id, this.title, {super.key});
  final String id, title;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(title)),
        body: FutureBuilder<dynamic>(
          future: _json('$_hadith/ara-$id.min.json', '$id.json'),
          builder: (context, snapshot) {
            if (snapshot.hasError) return Center(child: Text('تعذر التحميل: ${snapshot.error}'));
            if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
            final all = snapshot.data['hadiths'] as List;
            // Book names in this source are English, so books are listed by number.
            final books = <int, List<String>>{};
            for (final h in all) {
              final text = h['text'] as String;
              if (text.isEmpty) continue;
              books.putIfAbsent((h['reference']['book'] as num).toInt(), () => []).add(text);
            }
            final keys = books.keys.toList()..sort();
            return ListView.builder(
              itemCount: keys.length,
              itemBuilder: (context, i) => ListTile(
                title: Text('الكتاب ${keys[i]}'),
                subtitle: Text('${books[keys[i]]!.length} حديث'),
                onTap: () => _open(context, ReadScreen('$title - الكتاب ${keys[i]}', books[keys[i]]!)),
              ),
            );
          },
        ),
      );
}

class TafsirScreen extends StatelessWidget {
  const TafsirScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('التفسير الميسر')),
        body: ListView.builder(
          itemCount: 114,
          itemBuilder: (context, i) => ListTile(
            title: Text('سورة رقم ${i + 1}'),
            onTap: () => _guard(context, () async {
              final navigator = Navigator.of(context);
              final data = await _json('$_tafsir/${i + 1}.json', 'tafsir_${i + 1}.json') as List;
              navigator.push(MaterialPageRoute<void>(
                  builder: (_) => ReadScreen('تفسير سورة ${i + 1}',
                      [for (final a in data) 'الآية ${a['ayah']}: ${a['text']}'])));
            }),
          ),
        ),
      );
}

class ReadScreen extends StatefulWidget {
  const ReadScreen(this.title, this.items, {super.key});
  final String title;
  final List<String> items;

  @override
  State<ReadScreen> createState() => _ReadScreenState();
}

class _ReadScreenState extends State<ReadScreen> {
  final _tts = FlutterTts();
  int _run = 0;

  Future<void> _speak(String text) async {
    final run = ++_run;
    await _tts.stop();
    await _tts.setLanguage('ar');
    await _tts.awaitSpeakCompletion(true);
    // Android rejects very long utterances, so speak in small chunks.
    final words = text.split(' ');
    for (var i = 0; i < words.length && run == _run; i += 60) {
      await _tts.speak(words.skip(i).take(60).join(' '));
    }
  }

  @override
  void dispose() {
    _run++;
    _tts.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.title), actions: [
          IconButton(
              icon: const Icon(Icons.stop),
              onPressed: () {
                _run++;
                _tts.stop();
              }),
        ]),
        bottomNavigationBar: const SafeArea(
            child: Text('⚠ النص قيد المراجعة العلمية ولم يُعتمد بعد', textAlign: TextAlign.center)),
        body: ListView.separated(
          padding: const EdgeInsets.all(12),
          itemCount: widget.items.length,
          separatorBuilder: (_, __) => const Divider(),
          itemBuilder: (context, i) => ListTile(
            title: Text(widget.items[i], textDirection: TextDirection.rtl),
            trailing: IconButton(icon: const Icon(Icons.volume_up), onPressed: () => _speak(widget.items[i])),
          ),
        ),
      );
}
