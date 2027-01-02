import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';

import 'worship_data.dart';

class WorshipLibraryScreen extends StatelessWidget {
  const WorshipLibraryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('مكتبة الوضوء والصلاة'),
          bottom: const TabBar(
            tabs: [
              Tab(icon: Icon(Icons.water_drop_outlined), text: 'الوضوء'),
              Tab(icon: Icon(Icons.mosque_outlined), text: 'صفة الصلاة'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            _WorshipGuideView(isPrayer: false),
            _WorshipGuideView(isPrayer: true),
          ],
        ),
      ),
    );
  }
}

class _WorshipGuideView extends StatefulWidget {
  final bool isPrayer;
  const _WorshipGuideView({required this.isPrayer});

  @override
  State<_WorshipGuideView> createState() => _WorshipGuideViewState();
}

class _WorshipGuideViewState extends State<_WorshipGuideView> {
  late final Future<WorshipGuide> _future = widget.isPrayer ? loadPrayerGuide() : loadWuduGuide();
  final FlutterTts _tts = FlutterTts();
  int _activeStep = 0;
  bool _playingSequence = false;
  int _run = 0;
  String? _ttsError;

  @override
  void initState() {
    super.initState();
    _configureTts();
  }

  Future<void> _configureTts() async {
    try {
      await _tts.setLanguage('ar-SA');
      await _tts.setSpeechRate(0.42);
      await _tts.awaitSpeakCompletion(true);
    } catch (_) {}
  }

  @override
  void dispose() {
    _run++;
    _tts.stop();
    super.dispose();
  }

  Future<void> _speakStep(WorshipStep step) async {
    _run++;
    await _tts.stop();
    setState(() {
      _playingSequence = false;
      _ttsError = null;
    });
    try {
      await _tts.speak(step.audioText);
    } catch (_) {
      if (mounted) setState(() => _ttsError = 'تعذر تشغيل الصوت؛ تأكد من محرك النطق العربي.');
    }
  }

  Future<void> _playAll(List<WorshipStep> steps, {int startFrom = 0}) async {
    if (_playingSequence) {
      _run++;
      await _tts.stop();
      if (mounted) setState(() => _playingSequence = false);
      return;
    }
    final run = ++_run;
    setState(() {
      _playingSequence = true;
      _ttsError = null;
    });
    try {
      for (var i = startFrom; i < steps.length && run == _run; i++) {
        if (!mounted) return;
        setState(() => _activeStep = i);
        await _tts.speak(steps[i].audioText);
      }
    } catch (_) {
      if (mounted) setState(() => _ttsError = 'تعذر تشغيل الصوت المتتابع.');
    } finally {
      if (mounted && run == _run) setState(() => _playingSequence = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return FutureBuilder<WorshipGuide>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(child: Text('تعذر تحميل البيانات: ${snapshot.error}'));
        }
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        final guide = snapshot.data!;
        final steps = guide.steps;
        final current = steps[_activeStep.clamp(0, steps.length - 1)];

        return ListView(
          padding: const EdgeInsets.all(12),
          children: [
            Card(
              color: scheme.primary.withValues(alpha: 0.08),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Icon(Icons.info_outline, color: scheme.primary),
                    const SizedBox(width: 10),
                    Expanded(child: Text(guide.note, style: const TextStyle(fontSize: 12))),
                  ],
                ),
              ),
            ),
            if (widget.isPrayer && guide.rakahs.isNotEmpty) ...[
              Card(
                child: ExpansionTile(
                  leading: Icon(Icons.table_chart_outlined, color: scheme.primary),
                  title: const Text('عدد الركعات والسنن الرواتب', style: TextStyle(fontWeight: FontWeight.bold)),
                  children: [
                    for (final r in guide.rakahs)
                      ListTile(
                        dense: true,
                        title: Text(r.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text(
                          'الفرض: ${r.fard} • قبلها: ${r.sunnahBefore} • بعدها: ${r.sunnahAfter}',
                        ),
                      ),
                  ],
                ),
              ),
              Card(
                child: ExpansionTile(
                  leading: Icon(Icons.fact_check_outlined, color: scheme.primary),
                  title: const Text('أركان الصلاة الأساسية', style: TextStyle(fontWeight: FontWeight.bold)),
                  children: [
                    for (var i = 0; i < guide.pillars.length; i++)
                      ListTile(
                        dense: true,
                        leading: CircleAvatar(radius: 12, child: Text('${i + 1}', style: const TextStyle(fontSize: 11))),
                        title: Text(guide.pillars[i]),
                      ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => _playAll(steps, startFrom: _activeStep),
                    icon: Icon(_playingSequence ? Icons.stop : Icons.playlist_play),
                    label: Text(_playingSequence ? 'إيقاف الشرح المتتابع' : 'تشغيل متتابع للخطوات'),
                  ),
                ),
              ],
            ),
            if (_ttsError != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(_ttsError!, style: TextStyle(color: scheme.error), textAlign: TextAlign.center),
              ),
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Chip(label: Text('الخطوة ${current.step} من ${steps.length}')),
                        const Spacer(),
                        IconButton.filledTonal(
                          tooltip: 'استماع للخطوة',
                          icon: const Icon(Icons.volume_up),
                          onPressed: () => _speakStep(current),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.asset(current.image, height: 180, fit: BoxFit.cover),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      current.title,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      current.description,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 16, height: 1.7),
                    ),
                    if (current.dhikr.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: scheme.primary.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: scheme.secondary.withValues(alpha: 0.5)),
                        ),
                        child: Text(
                          current.dhikr,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontFamily: 'AmiriQuran', fontSize: 20, height: 1.8),
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        OutlinedButton.icon(
                          onPressed: _activeStep > 0 ? () => setState(() => _activeStep--) : null,
                          icon: const Icon(Icons.chevron_left),
                          label: const Text('السابقة'),
                        ),
                        OutlinedButton.icon(
                          onPressed: _activeStep < steps.length - 1 ? () => setState(() => _activeStep++) : null,
                          icon: const Icon(Icons.chevron_right),
                          label: const Text('التالية'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text('جميع الخطوات', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 6),
            for (var i = 0; i < steps.length; i++)
              Card(
                color: _activeStep == i ? scheme.primary.withValues(alpha: 0.12) : null,
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: _activeStep == i ? scheme.primary : scheme.primary.withValues(alpha: 0.15),
                    foregroundColor: _activeStep == i ? scheme.onPrimary : scheme.primary,
                    child: Text('${steps[i].step}'),
                  ),
                  title: Text(steps[i].title),
                  trailing: IconButton(
                    icon: const Icon(Icons.volume_up),
                    onPressed: () {
                      setState(() => _activeStep = i);
                      _speakStep(steps[i]);
                    },
                  ),
                  onTap: () => setState(() => _activeStep = i),
                ),
              ),
          ],
        );
      },
    );
  }
}
