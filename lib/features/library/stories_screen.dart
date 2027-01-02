import 'dart:convert';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
  final Set<String> _downloaded = {};
  String? _current;
  bool _playing = false;
  String? _loading;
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

  Future<Directory> _storiesDir() async {
    final root = await getApplicationDocumentsDirectory();
    return Directory('${root.path}/stories');
  }

  Future<void> _refreshDownloaded(List<String> names) async {
    final dir = await _storiesDir();
    final saved = <String>{};
    for (final name in names) {
      final f = File('${dir.path}/${name.split('/').last}');
      if (await f.exists()) saved.add(name);
    }
    if (mounted) {
      setState(() {
        _downloaded
          ..clear()
          ..addAll(saved);
      });
    }
  }

  Future<List<String>> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final cached = prefs.getStringList('stories_files_cache');
    try {
      final response = await http.get(Uri.https('archive.org', '/metadata/$_item')).timeout(const Duration(seconds: 30));
      if (response.statusCode == 200) {
        final data = jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
        final list = [
          for (final f in data['files'] as List)
            if ((f['name'] as String).toLowerCase().endsWith('.mp3')) f['name'] as String,
        ];
        await prefs.setStringList('stories_files_cache', list);
        _refreshDownloaded(list);
        return list;
      }
    } catch (_) {
      // Offline: fall back to cached list or locally downloaded files.
    }
    if (cached != null && cached.isNotEmpty) {
      _refreshDownloaded(cached);
      return cached;
    }
    final dir = await _storiesDir();
    if (await dir.exists()) {
      final local = dir
          .listSync()
          .whereType<File>()
          .where((f) => f.path.toLowerCase().endsWith('.mp3'))
          .map((f) => f.uri.pathSegments.last)
          .toList()
        ..sort();
      if (local.isNotEmpty) {
        _refreshDownloaded(local);
        return local;
      }
    }
    throw StateError('تعذر الاتصال بالإنترنت ولا توجد قصص محفوظة بعد');
  }

  /// Streaming these long files times out, so download once and play from disk.
  Future<File> _localFile(String name) async {
    final dir = await _storiesDir();
    final file = File('${dir.path}/${name.split('/').last}');
    if (await file.exists()) return file;
    await file.parent.create(recursive: true);
    final partial = File('${file.path}.part');
    final client = http.Client();
    try {
      final response = await client
          .send(http.Request('GET', Uri.https('archive.org', '/download/$_item/$name')))
          .timeout(const Duration(seconds: 60));
      if (response.statusCode != 200) throw StateError('خطأ من الخادم ${response.statusCode}');
      final total = response.contentLength ?? 0;
      var received = 0;
      final sink = partial.openWrite();
      try {
        await for (final chunk in response.stream.timeout(const Duration(seconds: 60))) {
          sink.add(chunk);
          received += chunk.length;
          if (mounted && total > 0) setState(() => _progress = received / total);
        }
      } finally {
        await sink.close();
      }
      final renamed = await partial.rename(file.path);
      if (mounted) setState(() => _downloaded.add(name));
      return renamed;
    } finally {
      client.close();
    }
  }

  Future<void> _deleteLocal(String name) async {
    final dir = await _storiesDir();
    final file = File('${dir.path}/${name.split('/').last}');
    if (await file.exists()) await file.delete();
    if (mounted) setState(() => _downloaded.remove(name));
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

  Future<void> _download(List<String> names) async {
    if (_loading != null) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      for (final name in names) {
        if (!mounted) return;
        setState(() {
          _loading = name;
          _progress = null;
        });
        await _localFile(name);
      }
      messenger.showSnackBar(const SnackBar(content: Text('تم التحميل')));
    } catch (error) {
      messenger.showSnackBar(const SnackBar(content: Text('تعذر التحميل. تأكد من الإنترنت.')));
    } finally {
      if (mounted) setState(() => _loading = null);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('قصص الأنبياء'), actions: [
          IconButton(
              tooltip: 'تحميل كل القصص',
              icon: const Icon(Icons.download_for_offline),
              onPressed: () async => _download(await _files)),
        ]),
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
            final list = snapshot.data!;
            return ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: list.length,
              itemBuilder: (context, i) {
                final name = list[i];
                final isSaved = _downloaded.contains(name);
                final title = name.split('/').last.replaceAll('.mp3', '').replaceAll('_', ' ');
                return Card(
                  child: ListTile(
                    leading: Icon(
                      _current == name && _playing ? Icons.pause_circle : Icons.play_circle,
                      color: Theme.of(context).colorScheme.primary,
                      size: 32,
                    ),
                    title: Text(title),
                    selected: _current == name,
                    subtitle: _loading == name
                        ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            const SizedBox(height: 4),
                            LinearProgressIndicator(value: _progress),
                            Text(_progress == null ? 'جارٍ الاتصال…' : 'جارٍ التحميل ${(_progress! * 100).toInt()}%'),
                          ])
                        : Text(isSaved ? 'متاح دون إنترنت' : 'اضغط للتشغيل أو التحميل'),
                    trailing: isSaved
                        ? IconButton(
                            tooltip: 'حذف من الجهاز',
                            icon: const Icon(Icons.offline_pin, color: Colors.green),
                            onPressed: () => _deleteLocal(name),
                          )
                        : IconButton(
                            tooltip: 'تحميل',
                            icon: const Icon(Icons.download),
                            onPressed: () => _download([name]),
                          ),
                    onTap: () => _toggle(name),
                  ),
                );
              },
            );
          },
        ),
      );
}
