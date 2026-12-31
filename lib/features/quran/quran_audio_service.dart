import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:path_provider/path_provider.dart';

class QuranAudioService {
  static final QuranAudioService _instance = QuranAudioService._internal();
  factory QuranAudioService() => _instance;
  QuranAudioService._internal();

  final AudioPlayer player = AudioPlayer();
  static const defaultReciter = 'مشاري العفاسي';

  String _baseUrl(String reciterName) {
    if (reciterName.contains('عبد الباسط')) return 'https://server7.mp3quran.net/abdulsamad/';
    if (reciterName.contains('المنشاوي')) return 'https://server10.mp3quran.net/minsh/';
    if (reciterName.contains('الحصري')) return 'https://server13.mp3quran.net/husr/';
    if (reciterName.contains('ماهر')) return 'https://server12.mp3quran.net/maher/';
    return 'https://server8.mp3quran.net/afs/';
  }

  String _reciterKey(String name) {
    if (name.contains('عبد الباسط')) return 'abdulsamad';
    if (name.contains('المنشاوي')) return 'minsh';
    if (name.contains('الحصري')) return 'husary';
    if (name.contains('ماهر')) return 'maher';
    return 'alafasy';
  }

  Future<File> _audioFile(int surahNumber, String reciterName) async {
    final directory = await getApplicationDocumentsDirectory();
    final audioDirectory = Directory('${directory.path}/quran_audio');
    if (!await audioDirectory.exists()) await audioDirectory.create(recursive: true);
    final number = surahNumber.toString().padLeft(3, '0');
    return File('${audioDirectory.path}/${number}_${_reciterKey(reciterName)}.mp3');
  }

  Future<bool> isDownloaded(int surahNumber, {String reciterName = defaultReciter}) async =>
      (await _audioFile(surahNumber, reciterName)).exists();

  Future<void> deleteSurah(int surahNumber, {String reciterName = defaultReciter}) async {
    final file = await _audioFile(surahNumber, reciterName);
    if (await file.exists()) await file.delete();
  }

  Future<void> downloadSurah(
    int surahNumber, {
    String reciterName = defaultReciter,
    void Function(double progress)? onProgress,
  }) async {
    if (surahNumber < 1 || surahNumber > 114) throw ArgumentError.value(surahNumber, 'surahNumber');
    final file = await _audioFile(surahNumber, reciterName);
    final partial = File('${file.path}.part');
    final url = '${_baseUrl(reciterName)}${surahNumber.toString().padLeft(3, '0')}.mp3';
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

  // Public audio URLs for Quran recitations (e.g. Everyayah / Islamic Network CDN)
  Future<void> playSurah(int surahNumber, String reciterName) async {
    await player.stop();
    var file = await _audioFile(surahNumber, reciterName);
    if (!await file.exists() && reciterName != defaultReciter) {
      final defaultFile = await _audioFile(surahNumber, defaultReciter);
      if (await defaultFile.exists()) file = defaultFile;
    }
    if (await file.exists()) {
      await player.play(DeviceFileSource(file.path));
    } else {
      final url = '${_baseUrl(reciterName)}${surahNumber.toString().padLeft(3, '0')}.mp3';
      await player.play(UrlSource(url));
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
