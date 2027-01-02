import 'dart:convert';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'quran_audio_service.dart';

const _shareChannel = MethodChannel('tariq/share');
final AudioPlayer ayahPlayer = AudioPlayer();

const bookmarksKey = 'ayah_bookmarks';

/// Tafsir/translation from alquran.cloud, cached for offline reading.
Future<String> _fetchEdition(int surah, int ayah, String edition) async {
  final prefs = await SharedPreferences.getInstance();
  final key = 'ayah_${edition}_${surah}_$ayah';
  final cached = prefs.getString(key);
  if (cached != null) return cached;
  final response = await http
      .get(Uri.parse('https://api.alquran.cloud/v1/ayah/$surah:$ayah/$edition'))
      .timeout(const Duration(seconds: 20));
  if (response.statusCode != 200) throw Exception('خطأ ${response.statusCode}');
  final text = (jsonDecode(utf8.decode(response.bodyBytes)) as Map)['data']['text'] as String;
  await prefs.setString(key, text);
  return text;
}

void _showText(BuildContext context, String title, Future<String> future, TextDirection direction) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => FractionallySizedBox(
      heightFactor: 0.7,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
          const Divider(),
          Expanded(
            child: FutureBuilder<String>(
              future: future,
              builder: (_, snapshot) {
                if (snapshot.hasError) {
                  return const Center(child: Text('تعذر التحميل. تأكد من الإنترنت أول مرة.'));
                }
                if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
                return SingleChildScrollView(
                  child: SelectableText(snapshot.data!,
                      textDirection: direction, style: const TextStyle(fontSize: 18, height: 1.8)),
                );
              },
            ),
          ),
        ]),
      ),
    ),
  );
}

Future<void> showAyahActions(
  BuildContext context, {
  required int surah,
  required String surahName,
  required int ayah,
  required String text,
}) async {
  final prefs = await SharedPreferences.getInstance();
  final id = '$surah:$ayah';
  final marks = prefs.getStringList(bookmarksKey) ?? [];
  final marked = marks.contains(id);
  if (!context.mounted) return;

  final action = await showModalBottomSheet<String>(
    context: context,
    builder: (sheet) {
      Widget item(String value, IconData icon, String label) => ListTile(
            leading: Icon(icon),
            title: Text(label),
            onTap: () => Navigator.pop(sheet, value),
          );
      return SafeArea(
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ListTile(title: Text('سورة $surahName • الآية $ayah', textAlign: TextAlign.center)),
            item('tafsir', Icons.menu_book, 'تفسير'),
            item('translation', Icons.translate, 'ترجمة'),
            item('bookmark', marked ? Icons.bookmark_remove : Icons.bookmark_add,
                marked ? 'إزالة العلامة المرجعية' : 'علامة مرجعية'),
            item('listen', Icons.headphones, 'الاستماع للآيات'),
            item('share', Icons.share, 'مشاركة'),
          ]),
        ),
      );
    },
  );
  if (action == null || !context.mounted) return;
  final messenger = ScaffoldMessenger.of(context);

  try {
    switch (action) {
      case 'tafsir':
        _showText(context, 'التفسير الميسر', _fetchEdition(surah, ayah, 'ar.muyassar'), TextDirection.rtl);
      case 'translation':
        _showText(context, 'Saheeh International', _fetchEdition(surah, ayah, 'en.sahih'), TextDirection.ltr);
      case 'bookmark':
        marked ? marks.remove(id) : marks.add(id);
        await prefs.setStringList(bookmarksKey, marks);
        messenger.showSnackBar(SnackBar(content: Text(marked ? 'أزيلت العلامة' : 'حفظت العلامة')));
      case 'listen':
        await QuranAudioService().stop();
        await ayahPlayer.stop();
        final file = '${surah.toString().padLeft(3, '0')}${ayah.toString().padLeft(3, '0')}.mp3';
        await ayahPlayer.play(UrlSource('https://everyayah.com/data/Alafasy_128kbps/$file'));
        messenger.showSnackBar(SnackBar(
          content: Text('تشغيل الآية $ayah — العفاسي'),
          action: SnackBarAction(label: 'إيقاف', onPressed: ayahPlayer.stop),
        ));
      case 'share':
        await _shareChannel.invokeMethod<void>('text', '﴿$text﴾ [$surahName: $ayah]\nطريق الهدى');
    }
  } catch (error) {
    messenger.showSnackBar(SnackBar(content: Text('تعذر تنفيذ الأمر: $error')));
  }
}
