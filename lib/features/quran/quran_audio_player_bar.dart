import 'dart:async';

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
  bool _paused = false;
  bool _downloaded = false;
  double? _progress;
  final List<StreamSubscription<dynamic>> _subs = [];

  @override
  void initState() {
    super.initState();
    final player = _audioService.player;
    _subs.add(player.onPlayerStateChanged.listen((state) {
      if (mounted) {
        setState(() {
          _isPlaying = state == PlayerState.playing;
          _paused = state == PlayerState.paused;
        });
      }
    }));
    _subs.add(player.onDurationChanged.listen((d) {
      if (mounted) setState(() => _duration = d);
    }));
    _subs.add(player.onPositionChanged.listen((p) {
      if (mounted) setState(() => _position = p);
    }));
    _audioService.loadSelected().then((_) => _refreshDownloaded());
  }

  @override
  void didUpdateWidget(QuranAudioPlayerBar old) {
    super.didUpdateWidget(old);
    if (old.surahNumber != widget.surahNumber) _reset();
  }

  @override
  void dispose() {
    for (final sub in _subs) {
      sub.cancel();
    }
    super.dispose();
  }

  Future<void> _reset() async {
    await _audioService.stop();
    _paused = false;
    _position = Duration.zero;
    _duration = Duration.zero;
    await _refreshDownloaded();
  }

  Future<void> _refreshDownloaded() async {
    final value = await _audioService.isDownloaded(widget.surahNumber);
    if (mounted) setState(() => _downloaded = value);
  }

  void _showError(Object error) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر التشغيل أو التنزيل: $error')));
  }

  Future<void> _togglePlay() async {
    try {
      if (_isPlaying) {
        await _audioService.pause();
      } else if (_paused) {
        await _audioService.resume();
      } else {
        await _audioService.playSurah(widget.surahNumber);
      }
    } catch (error) {
      _showError(error);
    }
  }

  Future<void> _download() async {
    setState(() => _progress = 0);
    try {
      await _audioService.downloadSurah(widget.surahNumber, onProgress: (v) {
        if (mounted) setState(() => _progress = v);
      });
    } catch (error) {
      _showError(error);
    }
    if (mounted) setState(() => _progress = null);
    await _refreshDownloaded();
  }

  Future<void> _chooseReciter() async {
    final future = _audioService.reciters();
    var query = '';
    final chosen = await showModalBottomSheet<Reciter>(
      context: context,
      isScrollControlled: true,
      builder: (context) => FractionallySizedBox(
        heightFactor: 0.85,
        child: StatefulBuilder(
          builder: (context, setSheet) => FutureBuilder<List<Reciter>>(
            future: future,
            builder: (context, snapshot) {
              if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
              final list = snapshot.data!.where((r) => r.name.contains(query)).toList();
              return Column(children: [
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: TextField(
                    decoration: InputDecoration(hintText: 'ابحث عن قارئ (${snapshot.data!.length} تلاوة)'),
                    onChanged: (v) => setSheet(() => query = v.trim()),
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    itemCount: list.length,
                    itemBuilder: (context, i) => ListTile(
                      title: Text(list[i].name),
                      enabled: list[i].has(widget.surahNumber),
                      onTap: () => Navigator.pop(context, list[i]),
                    ),
                  ),
                ),
              ]);
            },
          ),
        ),
      ),
    );
    if (chosen == null) return;
    await _audioService.select(chosen);
    await _reset();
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
              Flexible(
                child: TextButton.icon(
                  onPressed: _progress == null ? _chooseReciter : null,
                  icon: const Icon(Icons.record_voice_over),
                  label: Text(_audioService.selected.name, overflow: TextOverflow.ellipsis),
                ),
              ),
            ],
          ),
          if (_progress != null) LinearProgressIndicator(value: _progress),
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
              IconButton(
                tooltip: _downloaded ? 'محفوظة للاستماع دون إنترنت' : 'حفظ السورة بصوت هذا القارئ',
                icon: Icon(_downloaded ? Icons.download_done : Icons.download),
                onPressed: _downloaded || _progress != null ? null : _download,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
