import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../quran/ayah_actions.dart';
import '../quran/quran_screen.dart' show surahName;

Future<List<dynamic>> _quran() async => jsonDecode(await rootBundle.loadString('assets/quran.json')) as List;

void _open(BuildContext context, Widget screen) =>
    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => screen));

class BooksScreen extends StatelessWidget {
  const BooksScreen({super.key});

  @override
  Widget build(BuildContext context) {
    Widget entry(String title, Widget screen) => Card(
          child: ListTile(
            leading: const Icon(Icons.menu_book),
            title: Text(title),
            onTap: () => _open(context, screen),
          ),
        );
    Widget book(String title, String id) => entry(title, TextBookScreen(title: title, id: id));
    return Scaffold(
      appBar: AppBar(title: const Text('الكتب والأقسام')),
      body: ListView(padding: const EdgeInsets.all(12), children: [
        entry('صحيح البخاري', const HadithScreen(title: 'صحيح البخاري', id: 'bukhari')),
        entry('صحيح مسلم', const HadithScreen(title: 'صحيح مسلم', id: 'muslim')),
        entry('تفسير القرآن والمعاني', const TafsirIndexScreen()),
        entry('الرقية الشرعية', const VersesScreen(title: 'الرقية الشرعية', refs: [
          [1, 1, 7], [2, 255, 255], [2, 285, 286], [112, 1, 4], [113, 1, 5], [114, 1, 6],
        ])),
        entry('الإسراء والمعراج (من القرآن)', const VersesScreen(title: 'الإسراء والمعراج', refs: [
          [17, 1, 1], [53, 1, 18],
        ])),
        book('فقه السنة — السيد سابق', 'fiqh_sunnah'),
        book('المذاهب الأربعة', 'four_madhabs'),
        book('البداية والنهاية', 'bidaya_nihaya'),
        book('قصص الصحابة', 'sahaba'),
        book('زوجات الرسول ﷺ', 'wives'),
        book('مناسك الحج', 'manasik'),
        book('صحيح القصص', 'sahih_qasas'),
      ]),
    );
  }
}

class VersesScreen extends StatelessWidget {
  final String title;
  /// Each item is [surah, first ayah, last ayah].
  final List<List<int>> refs;

  const VersesScreen({super.key, required this.title, required this.refs});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(title)),
        body: FutureBuilder<List<dynamic>>(
          future: _quran(),
          builder: (context, snapshot) {
            if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
            return ListView(padding: const EdgeInsets.all(16), children: [
              for (final r in refs)
                for (var a = r[1]; a <= r[2]; a++)
                  ListTile(
                    title: Text('${snapshot.data![r[0] - 1]['v'][a - 1]} ﴿$a﴾',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontFamily: 'AmiriQuran', fontSize: 22, height: 2)),
                    subtitle: Text(surahName(r[0]), textAlign: TextAlign.center),
                    onTap: () => showAyahActions(context,
                        surah: r[0], surahName: surahName(r[0]), ayah: a, text: '${snapshot.data![r[0] - 1]['v'][a - 1]}'),
                  ),
            ]);
          },
        ),
      );
}

class TafsirIndexScreen extends StatelessWidget {
  const TafsirIndexScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('تفسير القرآن والمعاني')),
        body: FutureBuilder<List<dynamic>>(
          future: _quran(),
          builder: (context, snapshot) {
            if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
            return ListView.builder(
              itemCount: 114,
              itemBuilder: (context, i) => ListTile(
                title: Text('سورة ${surahName(i + 1)}'),
                onTap: () => _open(
                  context,
                  VersesScreen(title: 'سورة ${surahName(i + 1)}', refs: [
                    [i + 1, 1, (snapshot.data![i]['v'] as List).length],
                  ]),
                ),
              ),
            );
          },
        ),
      );
}

/// Downloads the collection once, then works offline.
class HadithScreen extends StatefulWidget {
  final String title;
  final String id;

  const HadithScreen({super.key, required this.title, required this.id});

  @override
  State<HadithScreen> createState() => _HadithScreenState();
}

class _HadithScreenState extends State<HadithScreen> {
  late Future<Map<int, List<dynamic>>> _books = _load();

  Future<Map<int, List<dynamic>>> _load() async {
    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/hadith_${widget.id}.json');
    if (!await file.exists()) {
      final response = await http
          .get(Uri.parse('https://cdn.jsdelivr.net/gh/fawazahmed0/hadith-api@1/editions/ara-${widget.id}.min.json'))
          .timeout(const Duration(minutes: 3));
      if (response.statusCode != 200) throw Exception('خطأ ${response.statusCode}');
      // Written under a temporary name so a cut download is never kept.
      final partial = await File('${file.path}.part').writeAsBytes(response.bodyBytes);
      await partial.rename(file.path);
    }
    final hadiths = (jsonDecode(await file.readAsString()) as Map)['hadiths'] as List;
    final books = <int, List<dynamic>>{};
    for (final h in hadiths) {
      if ((h['text'] as String).isEmpty) continue;
      books.putIfAbsent((h['reference']['book'] as num).toInt(), () => []).add(h);
    }
    return books;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.title)),
        body: FutureBuilder<Map<int, List<dynamic>>>(
          future: _books,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                CircularProgressIndicator(),
                SizedBox(height: 12),
                Text('جارٍ التحميل لأول مرة (حوالي 9 ميجا)'),
              ]));
            }
            if (snapshot.hasError) {
              return Center(
                child: FilledButton(
                  onPressed: () => setState(() => _books = _load()),
                  child: const Text('تعذر التحميل — إعادة المحاولة'),
                ),
              );
            }
            final entries = snapshot.data!.entries.toList();
            return ListView.builder(
              itemCount: entries.length,
              itemBuilder: (context, i) => ListTile(
                title: Text('الكتاب ${entries[i].key}'),
                subtitle: Text('${entries[i].value.first['text']}', maxLines: 2, overflow: TextOverflow.ellipsis),
                onTap: () => _open(
                  context,
                  Scaffold(
                    appBar: AppBar(title: Text('${widget.title} • الكتاب ${entries[i].key}')),
                    body: ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: entries[i].value.length,
                      separatorBuilder: (_, __) => const Divider(),
                      itemBuilder: (_, j) => SelectableText(
                        '${entries[i].value[j]['hadithnumber']} — ${entries[i].value[j]['text']}',
                        style: const TextStyle(fontSize: 18, height: 1.9),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      );
}

class TextBookScreen extends StatelessWidget {
  final String title;
  final String id;

  const TextBookScreen({super.key, required this.title, required this.id});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(title)),
        body: FutureBuilder<String>(
          future: rootBundle.loadString('assets/books/$id.txt'),
          builder: (context, snapshot) {
            if (snapshot.hasError) return const Center(child: Text('سيضاف هذا الكتاب قريباً إن شاء الله'));
            if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
            final lines = snapshot.data!.split('\n');
            return ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: lines.length,
              itemBuilder: (_, i) {
                final heading = lines[i].startsWith('#');
                return Text(
                  heading ? lines[i].substring(1).trim() : lines[i],
                  style: TextStyle(fontSize: heading ? 22 : 18, height: 1.8, fontWeight: heading ? FontWeight.bold : null),
                );
              },
            );
          },
        ),
      );
}
