import 'package:audioplayers/audioplayers.dart';

class QuranAudioService {
  static final QuranAudioService _instance = QuranAudioService._internal();
  factory QuranAudioService() => _instance;
  QuranAudioService._internal();

  final AudioPlayer player = AudioPlayer();

  // Public audio URLs for Quran recitations (e.g. Everyayah / Islamic Network CDN)
  Future<void> playSurah(int surahNumber, String reciterName) async {
    String baseURL = 'https://server8.mp3quran.net/afs/';
    if (reciterName.contains('عبد الباسط')) {
      baseURL = 'https://server7.mp3quran.net/abdulsamad/';
    } else if (reciterName.contains('المنشاوي')) {
      baseURL = 'https://server10.mp3quran.net/minsh/';
    } else if (reciterName.contains('الحصري')) {
      baseURL = 'https://server13.mp3quran.net/husr/';
    } else if (reciterName.contains('ماهر')) {
      baseURL = 'https://server12.mp3quran.net/maher/';
    }

    String sNum = surahNumber.toString().padLeft(3, '0');
    String url = '$baseURL$sNum.mp3';

    await player.stop();
    await player.play(UrlSource(url));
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
