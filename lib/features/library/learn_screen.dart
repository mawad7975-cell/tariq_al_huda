import 'dart:async';
import 'dart:convert';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../quran/quran_screen.dart' show surahName;

/// Verse-by-verse repetition, using per-ayah files from everyayah.com.
class LearnScreen extends StatefulWidget {
  const LearnScreen({super.key});

  @override
  State<LearnScreen> createState() => _LearnScreenState();
}

class _LearnScreenState extends State<LearnScreen> {
  static const _teachers = {
    'الحصري (المصحف المعلم)': 'Husary_Muallim_128kbps',
    'المنشاوي (معلم)': 'Minshawy_Teacher_128kbps',
  };
  final AudioPlayer _player = AudioPlayer();
  List<dynamic>? _quran;
  String _teacher = _teachers.values.first;
  int _surah = 114;
  int _repeat = 3;
  int? _ayah;
  int _run = 0;

  @override
  void initState() {
    super.initState();
    rootBundle.loadString('assets/quran.json').then((raw) {
      if (mounted) setState(() => _quran = jsonDecode(raw) as List);
    });
  }

  @override
  void dispose() {
    _run++;
    _player.dispose();
    super.dispose();
  }

  Future<void> _stop() async {
    _run++;
    await _player.stop();
    if (mounted) setState(() => _ayah = null);
  }

  /// Plays from [first] to the end of the surah, repeating every ayah.
  Future<void> _play(int first) async {
    await _stop();
    final run = _run;
    final count = (_quran![_surah - 1]['v'] as List).length;
    try {
      for (var ayah = first; ayah <= count; ayah++) {
        for (var i = 0; i < _repeat; i++) {
          if (run != _run || !mounted) return;
          setState(() => _ayah = ayah);
          final file = '${_surah.toString().padLeft(3, '0')}${ayah.toString().padLeft(3, '0')}.mp3';
          final finished = _player.onPlayerComplete.first;
          await _player.play(UrlSource('https://everyayah.com/data/$_teacher/$file'));
          await finished;
          if (run != _run || !mounted) return;
          // A pause so the learner can repeat after the sheikh.
          await Future<void>.delayed(const Duration(seconds: 3));
        }
      }
      if (run == _run && mounted) setState(() => _ayah = null);
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر التشغيل: $error')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final verses = _quran == null ? null : _quran![_surah - 1]['v'] as List;
    return Scaffold(
      appBar: AppBar(title: const Text('تعليم القرآن'), actions: [
        IconButton(icon: const Icon(Icons.stop), onPressed: _stop),
      ]),
      body: verses == null
          ? const Center(child: CircularProgressIndicator())
          : Column(children: [
              Wrap(alignment: WrapAlignment.center, spacing: 16, children: [
                DropdownButton<int>(
                  value: _surah,
                  items: [for (var i = 1; i <= 114; i++) DropdownMenuItem(value: i, child: Text(surahName(i)))],
                  onChanged: (v) {
                    _stop();
                    setState(() => _surah = v!);
                  },
                ),
                DropdownButton<String>(
                  value: _teacher,
                  items: [for (final t in _teachers.entries) DropdownMenuItem(value: t.value, child: Text(t.key))],
                  onChanged: (v) {
                    _stop();
                    setState(() => _teacher = v!);
                  },
                ),
                DropdownButton<int>(
                  value: _repeat,
                  items: [for (final n in [1, 3, 5, 7, 10]) DropdownMenuItem(value: n, child: Text('التكرار $n'))],
                  onChanged: (v) => setState(() => _repeat = v!),
                ),
              ]),
              const Text('اضغط على آية لتبدأ منها'),
              Expanded(
                child: ListView.builder(
                  itemCount: verses.length,
                  itemBuilder: (context, i) => ListTile(
                    selected: _ayah == i + 1,
                    title: Text(
                      '${verses[i]} ﴿${i + 1}﴾',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontFamily: 'AmiriQuran', fontSize: 22, height: 2),
                    ),
                    onTap: () => _play(i + 1),
                  ),
                ),
              ),
            ]),
    );
  }
}
