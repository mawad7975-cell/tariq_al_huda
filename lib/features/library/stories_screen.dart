import 'dart:convert';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/services/audio_cache.dart';

class StoriesScreen extends StatefulWidget {
  const StoriesScreen({super.key});

  @override
  State<StoriesScreen> createState() => _StoriesScreenState();
}

class _StoriesScreenState extends State<StoriesScreen> with WidgetsBindingObserver {
  // Only reviewed archive.org items belong here; never search the archive freely.
  static const _item = 'prophets_stories_Nabel-ElAwadde';
  final AudioPlayer _player = AudioPlayer();
  late Future<List<String>> _files = _load();
  String? _current;
  bool _playing = false;
  String? _loading;
  Set<String> _downloaded = {};
  double? _progress;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  int _savedSecond = 0;

  Future<void> _save() async {
    final name = _current;
    if (name == null || _position == Duration.zero) return;
    final position = _position, duration = _duration;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('story_pos_$name', position.inMilliseconds);
    await prefs.setInt('story_dur_$name', duration.inMilliseconds);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => _save();

  /// Returns where to start, or null if the dialog was dismissed.
  Future<Duration?> _startPosition(String name) async {
    final prefs = await SharedPreferences.getInstance();
    final position = prefs.getInt('story_pos_$name') ?? 0;
    final duration = prefs.getInt('story_dur_$name') ?? 0;
    if (!mounted) return null;
    if (position < 5000 || (duration > 0 && position >= duration * 0.95)) return Duration.zero;
    final saved = Duration(milliseconds: position);
    final label = '${saved.inMinutes}:${(saved.inSeconds % 60).toString().padLeft(2, '0')}';
    return showDialog<Duration>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('متابعة الاستماع'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, Duration.zero), child: const Text('من البداية')),
          FilledButton(onPressed: () => Navigator.pop(context, saved), child: Text('متابعة من $label')),
        ],
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _player.onDurationChanged.listen((d) => _duration = d);
    _player.onPositionChanged.listen((p) {
      _position = p;
      if ((p.inSeconds - _savedSecond).abs() >= 5) {
        _savedSecond = p.inSeconds;
        _save();
      }
    });
    _player.onPlayerStateChanged.listen((state) {
      if (mounted) setState(() => _playing = state == PlayerState.playing);
    });
  }

  @override
  void dispose() {
    _save();
    WidgetsBinding.instance.removeObserver(this);
    _player.dispose();
    super.dispose();
  }

  static String _base(String name) => name.split('/').last;

  Future<Directory> _folder() async {
    final root = await getApplicationDocumentsDirectory();
    return Directory('${root.path}/stories');
  }

  Future<Set<String>> _downloadedNames() async {
    final folder = await _folder();
    if (!await folder.exists()) return {};
    return {
      await for (final f in folder.list())
        if (f.path.endsWith('.mp3')) _base(f.path),
    };
  }

  /// The episode list is saved, so the screen opens without internet.
  Future<List<String>> _load() async {
    _downloaded = await _downloadedNames();
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getStringList('stories_index');
    if (saved != null && saved.isNotEmpty) return saved;
    try {
      final response = await http.get(Uri.https('archive.org', '/metadata/$_item')).timeout(const Duration(seconds: 30));
      if (response.statusCode != 200) throw StateError('${response.statusCode}');
      final data = jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
      final names = [
        for (final f in data['files'] as List)
          if ((f['name'] as String).toLowerCase().endsWith('.mp3')) f['name'] as String,
      ];
      if (names.isEmpty) throw StateError('empty');
      await prefs.setStringList('stories_index', names);
      return names;
    } catch (_) {
      // Offline after an update: show whatever is already on the phone.
      if (_downloaded.isNotEmpty) return _downloaded.toList()..sort();
      rethrow;
    }
  }

  Future<File> _localFile(String name) async {
    final file = await DownloadCache.fetch(
      Uri.https('archive.org', '/download/$_item/$name'),
      'stories',
      _base(name),
      onProgress: (p) {
        if (mounted) setState(() => _progress = p);
      },
    );
    _downloaded.add(_base(name));
    return file;
  }

  Future<void> _delete(String name) async {
    if (_current == name) {
      await _player.stop();
      _current = null;
    }
    final file = await DownloadCache.file('stories', _base(name));
    if (await file.exists()) await file.delete();
    if (mounted) setState(() => _downloaded.remove(_base(name)));
  }

  Future<void> _toggle(String name) async {
    if (_loading != null) return;
    try {
      if (_current == name && _playing) {
        await _player.pause();
        await _save();
      } else if (_current == name) {
        await _player.resume();
      } else {
        await _save();
        await _player.stop();
        setState(() {
          _loading = name;
          _progress = null;
        });
        final file = await _localFile(name);
        if (!mounted) return;
        final start = await _startPosition(name);
        if (start == null) return;
        _position = start;
        _duration = Duration.zero;
        setState(() => _current = name);
        await _player.play(DeviceFileSource(file.path), position: start);
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تعذر تحميل القصة. تأكد من الإنترنت وحاول مرة أخرى.')));
      }
    } finally {
      if (mounted) setState(() => _loading = null);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('قصص الأنبياء')),
        body: FutureBuilder<List<String>>(
          future: _files,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Center(
                child: TextButton(
                  onPressed: () => setState(() {
                    _files = _load();
                  }),
                  child: const Text('تعذر التحميل. تأكد من الإنترنت واضغط للمحاولة'),
                ),
              );
            }
            if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
            return ListView(children: [
              for (final name in snapshot.data!)
                ListTile(
                  leading: Icon(_current == name && _playing ? Icons.pause_circle : Icons.play_circle),
                  title: Text(name.split('/').last.replaceAll('.mp3', '')),
                  selected: _current == name,
                  subtitle: _loading == name
                      ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          LinearProgressIndicator(value: _progress),
                          Text(_progress == null ? 'جارٍ الاتصال…' : 'جارٍ التحميل ${(_progress! * 100).toInt()}%'),
                        ])
                      : Text(_downloaded.contains(_base(name)) ? 'محفوظة — تعمل بدون إنترنت' : 'تحتاج تحميل أول مرة'),
                  trailing: _downloaded.contains(_base(name))
                      ? IconButton(
                          tooltip: 'حذف من الهاتف',
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => _delete(name),
                        )
                      : const Icon(Icons.download_outlined),
                  onTap: () => _toggle(name),
                ),
            ]);
          },
        ),
      );
}
