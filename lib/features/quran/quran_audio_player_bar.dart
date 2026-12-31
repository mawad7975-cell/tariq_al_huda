import 'package:flutter/material.dart';
import 'package:audioplayers/audioplayers.dart';
import 'quran_audio_service.dart';

class QuranAudioPlayerBar extends StatefulWidget {
  final int surahNumber;
  final String surahName;

  const QuranAudioPlayerBar({
    super.key,
    required this.surahNumber,
    required this.surahName,
  });

  @override
  State<QuranAudioPlayerBar> createState() => _QuranAudioPlayerBarState();
}

class _QuranAudioPlayerBarState extends State<QuranAudioPlayerBar> {
  final QuranAudioService _audioService = QuranAudioService();
  bool _isPlaying = false;
  Duration _duration = Duration.zero;
  Duration _position = Duration.zero;
  String _selectedReciter = 'مشاري العفاسي';

  final List<Map<String, String>> _reciters = [
    {'name': 'مشاري العفاسي', 'id': 'ar.alafasy'},
    {'name': 'عبد الباسط عبد الصمد', 'id': 'ar.abdulbasit'},
    {'name': 'محمد صديق المنشاوي', 'id': 'ar.minshawi'},
    {'name': 'محمود خليل الحصري', 'id': 'ar.husary'},
    {'name': 'ماهر المعيقلي', 'id': 'ar.maher'},
  ];

  @override
  void initState() {
    super.initState();
    _initAudio();
  }

  void _initAudio() {
    _audioService.player.onPlayerStateChanged.listen((state) {
      if (mounted) {
        setState(() {
          _isPlaying = state == PlayerState.playing;
        });
      }
    });

    _audioService.player.onDurationChanged.listen((newDuration) {
      if (mounted) {
        setState(() {
          _duration = newDuration;
        });
      }
    });

    _audioService.player.onPositionChanged.listen((newPosition) {
      if (mounted) {
        setState(() {
          _position = newPosition;
        });
      }
    });
  }

  @override
  void dispose() {
    // Keep playing or stop depending on design. Usually keep or stop.
    super.dispose();
  }

  Future<void> _togglePlay() async {
    if (_isPlaying) {
      await _audioService.pause();
    } else {
      await _audioService.playSurah(widget.surahNumber, _selectedReciter);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    double maxVal = _duration.inMilliseconds.toDouble();
    double currentVal = _position.inMilliseconds.toDouble();
    if (maxVal <= 0) maxVal = 1.0;
    if (currentVal > maxVal) currentVal = maxVal;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 4,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'مشغل التلاوة: سورة ${widget.surahName}',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              DropdownButton<String>(
                value: _selectedReciter,
                isDense: true,
                items: _reciters.map((r) {
                  return DropdownMenuItem<String>(
                    value: r['name']!,
                    child: Text(r['name']!, style: const TextStyle(fontSize: 12)),
                  );
                }).toList(),
                onChanged: (val) {
                  if (val != null) {
                    setState(() => _selectedReciter = val);
                    if (_isPlaying) {
                      _audioService.playSurah(widget.surahNumber, _selectedReciter);
                    }
                  }
                },
              ),
            ],
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 3,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5),
            ),
            child: Slider(
              min: 0,
              max: maxVal,
              value: currentVal,
              onChanged: (v) {
                _audioService.seek(Duration(milliseconds: v.toInt()));
              },
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                icon: const Icon(Icons.replay_10),
                iconSize: 22,
                onPressed: () {
                  final newPos = _position - const Duration(seconds: 10);
                  _audioService.seek(newPos < Duration.zero ? Duration.zero : newPos);
                },
              ),
              const SizedBox(width: 8),
              CircleAvatar(
                radius: 20,
                backgroundColor: theme.colorScheme.primary,
                foregroundColor: Colors.white,
                child: IconButton(
                  icon: Icon(_isPlaying ? Icons.pause : Icons.play_arrow),
                  iconSize: 22,
                  onPressed: _togglePlay,
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                icon: const Icon(Icons.stop),
                iconSize: 22,
                onPressed: () => _audioService.stop(),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
