import 'dart:convert';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

class StoriesScreen extends StatefulWidget {
  const StoriesScreen({super.key});

  @override
  State<StoriesScreen> createState() => _StoriesScreenState();
}

class _StoriesScreenState extends State<StoriesScreen> {
  // Only reviewed archive.org items belong here; never search the archive freely.
  static const _item = 'prophets_stories_Nabel-ElAwadde';
  final AudioPlayer _player = AudioPlayer();
  late Future<List<String>> _files = _load();
  String? _current;
  bool _playing = false;
  String? _loading;
  double? _progress;

  @override
  void initState() {
    super.initState();
    _player.onPlayerStateChanged.listen((state) {
      if (mounted) setState(() => _playing = state == PlayerState.playing);
    });
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  Future<List<String>> _load() async {
    final response = await http.get(Uri.https('archive.org', '/metadata/$_item')).timeout(const Duration(seconds: 30));
    if (response.statusCode != 200) throw StateError('${response.statusCode}');
    final data = jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    return [
      for (final f in data['files'] as List)
        if ((f['name'] as String).toLowerCase().endsWith('.mp3')) f['name'] as String,
    ];
  }

  /// Streaming these long files times out, so download once and play from disk.
  Future<File> _localFile(String name) async {
    final root = await getApplicationDocumentsDirectory();
    final file = File('${root.path}/stories/${name.split('/').last}');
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
      return partial.rename(file.path);
    } finally {
      client.close();
    }
  }

  Future<void> _toggle(String name) async {
    if (_loading != null) return;
    try {
      if (_current == name && _playing) {
        await _player.pause();
      } else if (_current == name) {
        await _player.resume();
      } else {
        await _player.stop();
        setState(() {
          _loading = name;
          _progress = null;
        });
        final file = await _localFile(name);
        if (!mounted) return;
        setState(() => _current = name);
        await _player.play(DeviceFileSource(file.path));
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
                      : null,
                  onTap: () => _toggle(name),
                ),
            ]);
          },
        ),
      );
}
