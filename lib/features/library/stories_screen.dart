import 'dart:convert';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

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

  Future<void> _toggle(String name) async {
    try {
      if (_current == name && _playing) {
        await _player.pause();
      } else if (_current == name) {
        await _player.resume();
      } else {
        setState(() => _current = name);
        await _player.play(UrlSource(Uri.https('archive.org', '/download/$_item/$name').toString()));
      }
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر التشغيل: $error')));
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
                  onTap: () => _toggle(name),
                ),
            ]);
          },
        ),
      );
}
