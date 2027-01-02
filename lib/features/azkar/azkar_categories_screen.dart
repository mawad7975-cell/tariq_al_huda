import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';

import 'azkar_data.dart';

class AzkarCategoriesScreen extends StatefulWidget {
  final bool duas;

  const AzkarCategoriesScreen({super.key, required this.duas});

  @override
  State<AzkarCategoriesScreen> createState() => _AzkarCategoriesScreenState();
}

class _AzkarCategoriesScreenState extends State<AzkarCategoriesScreen> {
  late final Future<List<AzkarCategory>> _future = loadAzkar();
  String _query = '';
  final AudioPlayer _groupPlayer = AudioPlayer();
  String? _playingGroupId;
  int _playRun = 0;
  final Map<String, String> _downloadingGroup = {};
  final Set<String> _downloadedGroups = {};

  static bool _isDua(String title) => RegExp('دعاء|الدعاء|أدعية|الاستغفار').hasMatch(title);

  @override
  void dispose() {
    _playRun++;
    _groupPlayer.dispose();
    super.dispose();
  }

  Future<void> _checkGroupOffline(AzkarGroup group) async {
    final audioCats = group.audioCategories;
    if (audioCats.isEmpty) return;
    var allSaved = true;
    for (final c in audioCats) {
      if (!await isAzkarAudioDownloaded(c)) {
        allSaved = false;
        break;
      }
    }
    if (mounted && allSaved) {
      setState(() => _downloadedGroups.add(group.id));
    }
  }

  Future<void> _downloadGroup(AzkarGroup group) async {
    if (_downloadingGroup.containsKey(group.id)) return;
    final messenger = ScaffoldMessenger.of(context);
    final total = group.audioCategories.length;
    if (total == 0) {
      messenger.showSnackBar(const SnackBar(content: Text('هذه المجموعة نصية متاحة دون إنترنت بالفعل.')));
      return;
    }
    setState(() => _downloadingGroup[group.id] = '0 / $total');
    try {
      await downloadAzkarGroupAudio(
        group.categories,
        onProgress: (done, all) {
          if (mounted) setState(() => _downloadingGroup[group.id] = '$done / $all');
        },
      );
      if (mounted) {
        setState(() {
          _downloadingGroup.remove(group.id);
          _downloadedGroups.add(group.id);
        });
        messenger.showSnackBar(SnackBar(content: Text('تم تحميل صوتيات «${group.title}» للعمل دون إنترنت.')));
      }
    } catch (e) {
      if (mounted) {
        setState(() => _downloadingGroup.remove(group.id));
        messenger.showSnackBar(SnackBar(content: Text('تعذر التحميل: $e')));
      }
    }
  }

  Future<void> _toggleGroupAudio(AzkarGroup group) async {
    if (_playingGroupId == group.id) {
      _playRun++;
      await _groupPlayer.stop();
      if (mounted) setState(() => _playingGroupId = null);
      return;
    }
    final audioCats = group.audioCategories;
    if (audioCats.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('افتح أي قسم للاستماع إليه عبر القارئ الصوتي.')),
      );
      return;
    }
    final run = ++_playRun;
    setState(() => _playingGroupId = group.id);
    try {
      for (final cat in audioCats) {
        if (run != _playRun || !mounted) return;
        final file = await ensureAzkarAudioFile(cat);
        if (run != _playRun || !mounted) return;
        final done = _groupPlayer.onPlayerComplete.first;
        await _groupPlayer.play(DeviceFileSource(file.path));
        await done;
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر التشغيل: $e')));
      }
    } finally {
      if (mounted && run == _playRun) {
        setState(() => _playingGroupId = null);
      }
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<AzkarCategory>>(
        future: _future,
        builder: (context, snapshot) {
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          final filteredCats = snapshot.data!
              .where((c) => _isDua(c.title) == widget.duas)
              .toList();

          if (_query.isNotEmpty) {
            final matched = filteredCats.where((c) => c.title.contains(_query)).toList();
            return Column(children: [
              _searchBar(),
              Expanded(
                child: matched.isEmpty
                    ? const Center(child: Text('لا توجد نتائج مطابقة'))
                    : ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        itemCount: matched.length,
                        itemBuilder: (context, i) => _categoryTile(matched[i]),
                      ),
              ),
            ]);
          }

          final groups = groupAzkarCategories(filteredCats);
          return Column(children: [
            _searchBar(),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
                itemCount: groups.length,
                itemBuilder: (context, i) {
                  final group = groups[i];
                  if (!_downloadedGroups.contains(group.id)) {
                    _checkGroupOffline(group);
                  }
                  final isPlaying = _playingGroupId == group.id;
                  final progress = _downloadingGroup[group.id];
                  final isOffline = _downloadedGroups.contains(group.id) || group.audioCategories.isEmpty;

                  return Card(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(builder: (_) => AzkarGroupScreen(group: group)),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                CircleAvatar(
                                  backgroundColor: Theme.of(context).colorScheme.primary.withValues(alpha: 0.14),
                                  child: Icon(group.icon, color: Theme.of(context).colorScheme.primary),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(group.title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${group.categories.length} قسم • ${group.categories.fold<int>(0, (s, c) => s + c.items.length)} ذكر',
                                        style: Theme.of(context).textTheme.bodySmall,
                                      ),
                                    ],
                                  ),
                                ),
                                if (isOffline)
                                  const Icon(Icons.offline_pin, color: Colors.green, size: 20),
                                const SizedBox(width: 4),
                                const Icon(Icons.chevron_left),
                              ],
                            ),
                            if (group.audioCategories.isNotEmpty) ...[
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      onPressed: () => _toggleGroupAudio(group),
                                      icon: Icon(isPlaying ? Icons.stop : Icons.play_arrow, size: 18),
                                      label: Text(isPlaying ? 'إيقاف' : 'استماع للمجموعة'),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: FilledButton.tonalIcon(
                                      onPressed: progress != null ? null : () => _downloadGroup(group),
                                      icon: Icon(
                                        isOffline ? Icons.download_done : Icons.download,
                                        size: 18,
                                      ),
                                      label: Text(progress ?? (isOffline ? 'محمّلة' : 'تحميل المجموعة')),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ]);
        },
      );

  Widget _searchBar() => Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
        child: TextField(
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.search),
            hintText: widget.duas ? 'ابحث في الأدعية...' : 'ابحث في الأذكار...',
            isDense: true,
          ),
          onChanged: (v) => setState(() => _query = v.trim()),
        ),
      );

  Widget _categoryTile(AzkarCategory category) => Card(
        child: ListTile(
          leading: Icon(Icons.auto_awesome, color: Theme.of(context).colorScheme.primary),
          title: Text(category.title),
          subtitle: Text('${category.items.length} ذكر${category.audioUrl != null ? ' • يتوفر صوت' : ''}'),
          trailing: const Icon(Icons.chevron_left),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute<void>(builder: (_) => AzkarDetailScreen(category: category)),
          ),
        ),
      );
}

class AzkarGroupScreen extends StatefulWidget {
  final AzkarGroup group;
  const AzkarGroupScreen({super.key, required this.group});

  @override
  State<AzkarGroupScreen> createState() => _AzkarGroupScreenState();
}

class _AzkarGroupScreenState extends State<AzkarGroupScreen> {
  final AudioPlayer _player = AudioPlayer();
  int? _playingIndex;
  int _run = 0;
  String? _downloadLabel;
  final Set<int> _downloaded = {};

  @override
  void initState() {
    super.initState();
    _refreshDownloaded();
  }

  @override
  void dispose() {
    _run++;
    _player.dispose();
    super.dispose();
  }

  Future<void> _refreshDownloaded() async {
    final saved = <int>{};
    for (var i = 0; i < widget.group.categories.length; i++) {
      if (await isAzkarAudioDownloaded(widget.group.categories[i])) {
        saved.add(i);
      }
    }
    if (mounted) {
      setState(() {
        _downloaded
          ..clear()
          ..addAll(saved);
      });
    }
  }

  Future<void> _downloadAll() async {
    if (_downloadLabel != null) return;
    final messenger = ScaffoldMessenger.of(context);
    final total = widget.group.audioCategories.length;
    if (total == 0) return;
    setState(() => _downloadLabel = '0 / $total');
    try {
      await downloadAzkarGroupAudio(
        widget.group.categories,
        onProgress: (done, all) {
          if (mounted) setState(() => _downloadLabel = '$done / $all');
        },
      );
      await _refreshDownloaded();
      messenger.showSnackBar(const SnackBar(content: Text('تم تحميل صوتيات المجموعة بالكامل')));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('تعذر التحميل: $e')));
    } finally {
      if (mounted) setState(() => _downloadLabel = null);
    }
  }

  Future<void> _playGroup() async {
    if (_playingIndex != null) {
      _run++;
      await _player.stop();
      if (mounted) setState(() => _playingIndex = null);
      return;
    }
    final run = ++_run;
    try {
      for (var i = 0; i < widget.group.categories.length; i++) {
        final cat = widget.group.categories[i];
        if (cat.audioUrl == null) continue;
        if (run != _run || !mounted) return;
        setState(() => _playingIndex = i);
        final file = await ensureAzkarAudioFile(cat);
        if (run != _run || !mounted) return;
        _downloaded.add(i);
        final done = _player.onPlayerComplete.first;
        await _player.play(DeviceFileSource(file.path));
        await done;
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر التشغيل: $e')));
    } finally {
      if (mounted && run == _run) setState(() => _playingIndex = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasAudio = widget.group.audioCategories.isNotEmpty;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.group.title),
        actions: [
          if (hasAudio)
            IconButton(
              tooltip: _playingIndex != null ? 'إيقاف الاستماع' : 'استماع للمجموعة كلها',
              icon: Icon(_playingIndex != null ? Icons.stop : Icons.playlist_play),
              onPressed: _playGroup,
            ),
          if (hasAudio)
            IconButton(
              tooltip: 'تحميل المجموعة كلها',
              icon: const Icon(Icons.download_for_offline),
              onPressed: _downloadAll,
            ),
        ],
      ),
      body: Column(
        children: [
          if (_downloadLabel != null)
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                  const SizedBox(width: 12),
                  Text('جارٍ تحميل صوتيات المجموعة: $_downloadLabel'),
                ],
              ),
            ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: widget.group.categories.length,
              itemBuilder: (context, i) {
                final cat = widget.group.categories[i];
                final isPlaying = _playingIndex == i;
                final isSaved = _downloaded.contains(i);
                return Card(
                  child: ListTile(
                    leading: Icon(
                      isPlaying ? Icons.graphic_eq : Icons.auto_awesome,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    title: Text(cat.title),
                    subtitle: Text('${cat.items.length} ذكر${isSaved ? ' • محمّل' : ''}'),
                    trailing: isSaved
                        ? const Icon(Icons.offline_pin, color: Colors.green, size: 20)
                        : const Icon(Icons.chevron_left),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(builder: (_) => AzkarDetailScreen(category: cat)),
                    ).then((_) => _refreshDownloaded()),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class AzkarDetailScreen extends StatefulWidget {
  final AzkarCategory category;
  final bool autoPlay;
  const AzkarDetailScreen({super.key, required this.category, this.autoPlay = false});

  @override
  State<AzkarDetailScreen> createState() => _AzkarDetailScreenState();
}

class _AzkarDetailScreenState extends State<AzkarDetailScreen> {
  final FlutterTts _tts = FlutterTts();
  int? _speakingIndex;
  bool _continuousTts = false;
  String? _ttsError;
  final AudioPlayer _player = AudioPlayer();
  bool _playingRecording = false;
  bool _downloading = false;
  bool _downloaded = false;
  late final List<int> _remaining;

  @override
  void initState() {
    super.initState();
    _remaining = [for (final item in widget.category.items) item.count];
    _checkOffline();
    _tts.setStartHandler(() {
      if (mounted) setState(() => _ttsError = null);
    });
    _tts.setCompletionHandler(() {
      if (!mounted) return;
      if (_continuousTts && _speakingIndex != null && _speakingIndex! + 1 < widget.category.items.length) {
        final next = _speakingIndex! + 1;
        _speakIndex(next);
      } else {
        setState(() {
          _speakingIndex = null;
          _continuousTts = false;
        });
      }
    });
    _tts.setCancelHandler(() {
      if (mounted) {
        setState(() {
          _speakingIndex = null;
          _continuousTts = false;
        });
      }
    });
    _tts.setErrorHandler((message) {
      if (mounted) {
        setState(() {
          _speakingIndex = null;
          _continuousTts = false;
          _ttsError = 'تعذر تشغيل النطق. تأكد من تثبيت صوت عربي في إعدادات تحويل النص إلى كلام.';
        });
      }
    });
    _configureArabicVoice();
    _player.onPlayerStateChanged.listen((state) {
      if (mounted) setState(() => _playingRecording = state == PlayerState.playing);
    });
    if (widget.autoPlay && widget.category.audioUrl != null) _toggleRecording();
  }

  Future<void> _checkOffline() async {
    final saved = await isAzkarAudioDownloaded(widget.category);
    if (mounted) setState(() => _downloaded = saved);
  }

  Future<void> _downloadRecording() async {
    if (_downloading || widget.category.audioUrl == null) return;
    setState(() => _downloading = true);
    try {
      await ensureAzkarAudioFile(widget.category);
      if (mounted) {
        setState(() => _downloaded = true);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم حفظ التسجيل للاستماع دون إنترنت')));
      }
    } catch (_) {
      if (mounted) setState(() => _ttsError = 'تعذر تحميل التسجيل. تأكد من الإنترنت.');
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  Future<void> _toggleRecording() async {
    try {
      if (_playingRecording) {
        await _player.pause();
      } else if (_player.state == PlayerState.paused) {
        await _player.resume();
      } else {
        await _tts.stop();
        setState(() => _downloading = true);
        final file = await ensureAzkarAudioFile(widget.category);
        if (!mounted) return;
        setState(() {
          _downloaded = true;
          _downloading = false;
        });
        await _player.play(DeviceFileSource(file.path));
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _downloading = false;
          _ttsError = 'تعذر تشغيل التسجيل. تأكد من الإنترنت عند التحميل لأول مرة.';
        });
      }
    }
  }

  Future<void> _configureArabicVoice() async {
    try {
      final languages = (await _tts.getLanguages).map((e) => e.toString()).toList();
      final arabic = languages.firstWhere((language) => language.toLowerCase().startsWith('ar'), orElse: () => 'ar-SA');
      await _tts.setLanguage(arabic);
      await _tts.setSpeechRate(0.42);
      await _tts.setPitch(1.0);
    } catch (_) {
      // Use the system voice if the engine does not expose a language list.
    }
  }

  Future<void> _speakIndex(int index) async {
    setState(() {
      _speakingIndex = index;
      _ttsError = null;
    });
    try {
      await _tts.speak(widget.category.items[index].text);
    } catch (_) {
      if (mounted) {
        setState(() {
          _speakingIndex = null;
          _continuousTts = false;
          _ttsError = 'تعذر تشغيل النطق. تحقق من وجود محرك نطق عربي على الجهاز.';
        });
      }
    }
  }

  Future<void> _toggleSpeech(int index) async {
    if (_speakingIndex == index) {
      _continuousTts = false;
      await _tts.stop();
      if (mounted) setState(() => _speakingIndex = null);
      return;
    }
    _continuousTts = false;
    await _tts.stop();
    if (!mounted) return;
    await _speakIndex(index);
  }

  Future<void> _toggleContinuousTts() async {
    if (_continuousTts) {
      _continuousTts = false;
      await _tts.stop();
      if (mounted) setState(() => _speakingIndex = null);
      return;
    }
    await _player.stop();
    _continuousTts = true;
    await _speakIndex(0);
  }

  void _decrement(int index) {
    if (_remaining[index] <= 0) return;
    HapticFeedback.lightImpact();
    setState(() => _remaining[index]--);
  }

  void _resetCounts() {
    setState(() {
      for (var i = 0; i < widget.category.items.length; i++) {
        _remaining[i] = widget.category.items[i].count;
      }
    });
  }

  @override
  void dispose() {
    _continuousTts = false;
    _tts.stop();
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.category.title),
        actions: [
          IconButton(
            tooltip: 'إعادة ضبط العدادات',
            icon: const Icon(Icons.refresh),
            onPressed: _resetCounts,
          ),
          if (widget.category.audioUrl != null)
            IconButton(
              tooltip: _downloaded ? 'محمّل دون إنترنت' : 'تحميل الصوت',
              icon: _downloading
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : Icon(_downloaded ? Icons.offline_pin : Icons.download),
              onPressed: _downloaded ? null : _downloadRecording,
            ),
        ],
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: widget.category.items.length + 1,
        itemBuilder: (context, idx) {
          if (idx == 0) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (widget.category.audioUrl != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: FilledButton.icon(
                      onPressed: _toggleRecording,
                      icon: Icon(_playingRecording ? Icons.pause : Icons.play_arrow),
                      label: Text(_playingRecording
                          ? 'إيقاف مؤقت'
                          : (_downloaded ? 'تشغيل التسجيل (دون إنترنت)' : 'تحميل وتشغيل التسجيل الكامل')),
                    ),
                  ),
                OutlinedButton.icon(
                  onPressed: _toggleContinuousTts,
                  icon: Icon(_continuousTts ? Icons.stop : Icons.record_voice_over),
                  label: Text(_continuousTts ? 'إيقاف القراءة المتواصلة' : 'قراءة متواصلة لجميع الأذكار'),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                  child: Text('اضغط على البطاقة أو العداد لحساب التكرار تلقائياً.', textAlign: TextAlign.center),
                ),
                if (_ttsError != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(_ttsError!, style: TextStyle(color: scheme.error), textAlign: TextAlign.center),
                  ),
              ],
            );
          }

          final index = idx - 1;
          final item = widget.category.items[index];
          final rem = _remaining[index];
          final done = rem == 0;
          final isSpeaking = _speakingIndex == index;

          return Card(
            color: done ? scheme.primary.withValues(alpha: 0.08) : null,
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => _decrement(index),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: scheme.primary.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text('${index + 1} / ${widget.category.items.length}',
                              style: TextStyle(color: scheme.primary, fontWeight: FontWeight.bold)),
                        ),
                        const Spacer(),
                        IconButton.filledTonal(
                          tooltip: isSpeaking ? 'إيقاف الاستماع' : 'استمع إلى الذكر',
                          onPressed: () => _toggleSpeech(index),
                          icon: Icon(isSpeaking ? Icons.stop : Icons.volume_up),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      item.text,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(height: 1.9),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Chip(
                          avatar: Icon(
                            done ? Icons.check_circle : Icons.touch_app,
                            size: 18,
                            color: done ? Colors.green : scheme.primary,
                          ),
                          label: Text(done ? 'تم بحمد الله (${item.count})' : 'المتبقي: $rem من ${item.count}'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
