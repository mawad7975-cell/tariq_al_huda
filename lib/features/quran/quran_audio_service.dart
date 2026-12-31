import 'dart:convert';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class Reciter {
  final String name;
  final String server;
  /// Empty means all 114 surahs.
  final List<int> surahs;

  const Reciter(this.name, this.server, [this.surahs = const []]);

  static const builtIn = <Reciter>[
    Reciter('مشاري العفاسي', 'https://server8.mp3quran.net/afs/'),
    Reciter('عبد الباسط عبد الصمد', 'https://server7.mp3quran.net/abdulsamad/'),
    Reciter('محمد صديق المنشاوي', 'https://server10.mp3quran.net/minsh/'),
    Reciter('محمود خليل الحصري', 'https://server13.mp3quran.net/husr/'),
    Reciter('ماهر المعيقلي', 'https://server12.mp3quran.net/maher/'),
  ];

  // Keeps the file names used by earlier versions, so old downloads still work.
  static const _oldKeys = ['alafasy', 'abdulsamad', 'minsh', 'husary', 'maher'];

  String get key {
    final old = builtIn.indexWhere((r) => r.server == server);
    if (old >= 0) return _oldKeys[old];
    return server.replaceFirst('https://', '').replaceAll(RegExp(r'[^a-zA-Z0-9]'), '_');
  }

  bool has(int surah) => surahs.isEmpty || surahs.contains(surah);

  String url(int surah) => '$server${surah.toString().padLeft(3, '0')}.mp3';

  Map<String, dynamic> toJson() => {'name': name, 'server': server, 'surahs': surahs};

  factory Reciter.fromJson(Map<String, dynamic> json) => Reciter(
        json['name'] as String,
        json['server'] as String,
        (json['surahs'] as List).cast<int>(),
      );
}

class QuranAudioService {
  static final QuranAudioService _instance = QuranAudioService._internal();
  factory QuranAudioService() => _instance;
  QuranAudioService._internal();

  final AudioPlayer player = AudioPlayer();
  Reciter selected = Reciter.builtIn.first;

  Future<void> loadSelected() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('quran_reciter');
    if (raw != null) selected = Reciter.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  Future<void> select(Reciter reciter) async {
    selected = reciter;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('quran_reciter', jsonEncode(reciter.toJson()));
  }

  /// Every reciter published by mp3quran.net; cached so the list opens offline.
  Future<List<Reciter>> reciters() async {
    final prefs = await SharedPreferences.getInstance();
    var body = prefs.getString('quran_reciters_cache');
    try {
      final response = await http
          .get(Uri.parse('https://mp3quran.net/api/v3/reciters?language=ar'))
          .timeout(const Duration(seconds: 20));
      if (response.statusCode == 200) {
        body = utf8.decode(response.bodyBytes);
        await prefs.setString('quran_reciters_cache', body);
      }
    } catch (_) {
      // Offline: fall back to the cached or built-in list.
    }
    if (body == null) return Reciter.builtIn;
    final list = <Reciter>[];
    for (final r in (jsonDecode(body) as Map)['reciters'] as List) {
      for (final m in r['moshaf'] as List) {
        list.add(Reciter(
          '${r['name']} — ${m['name']}',
          m['server'] as String,
          (m['surah_list'] as String).split(',').map(int.tryParse).whereType<int>().toList(),
        ));
      }
    }
    return list.isEmpty ? Reciter.builtIn : list;
  }

  Future<File> _audioFile(int surahNumber, Reciter reciter) async {
    final directory = await getApplicationDocumentsDirectory();
    final audioDirectory = Directory('${directory.path}/quran_audio');
    if (!await audioDirectory.exists()) await audioDirectory.create(recursive: true);
    final number = surahNumber.toString().padLeft(3, '0');
    return File('${audioDirectory.path}/${number}_${reciter.key}.mp3');
  }

  Future<bool> isDownloaded(int surahNumber) async =>
      (await _audioFile(surahNumber, selected)).exists();

  Future<void> deleteSurah(int surahNumber) async {
    final file = await _audioFile(surahNumber, selected);
    if (await file.exists()) await file.delete();
  }

  Future<void> downloadSurah(
    int surahNumber, {
    void Function(double progress)? onProgress,
  }) async {
    if (surahNumber < 1 || surahNumber > 114) throw ArgumentError.value(surahNumber, 'surahNumber');
    final reciter = selected;
    if (!reciter.has(surahNumber)) throw StateError('السورة غير متاحة لهذا القارئ');
    final file = await _audioFile(surahNumber, reciter);
    final partial = File('${file.path}.part');
    final url = reciter.url(surahNumber);
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 30);
    try {
      final request = await client.getUrl(Uri.parse(url));
      final response = await request.close().timeout(const Duration(seconds: 45));
      if (response.statusCode != HttpStatus.ok) {
        throw HttpException('فشل تنزيل التلاوة (${response.statusCode})', uri: Uri.parse(url));
      }
      final sink = partial.openWrite();
      var received = 0;
      final total = response.contentLength;
      try {
        await for (final chunk in response) {
          sink.add(chunk);
          received += chunk.length;
          if (total > 0) onProgress?.call(received / total);
        }
        await sink.flush();
      } finally {
        await sink.close();
      }
      if (await file.exists()) await file.delete();
      await partial.rename(file.path);
      onProgress?.call(1);
    } catch (_) {
      if (await partial.exists()) await partial.delete();
      rethrow;
    } finally {
      client.close(force: true);
    }
  }

  Future<void> playSurah(int surahNumber) async {
    await player.stop();
    final reciter = selected;
    final file = await _audioFile(surahNumber, reciter);
    if (await file.exists()) {
      await player.play(DeviceFileSource(file.path));
    } else {
      if (!reciter.has(surahNumber)) throw StateError('السورة غير متاحة لهذا القارئ');
      await player.play(UrlSource(reciter.url(surahNumber)));
    }
  }

  Future<void> pause() async {
    await player.pause();
  }

  Future<void> resume() async {
    await player.resume();
  }

  Future<void> stop() async {
    await player.stop();
  }

  Future<void> seek(Duration position) async {
    await player.seek(position);
  }
}
