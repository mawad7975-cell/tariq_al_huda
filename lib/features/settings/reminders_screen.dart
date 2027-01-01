import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/services/reminder_service.dart';

class RemindersScreen extends StatefulWidget {
  const RemindersScreen({super.key});

  @override
  State<RemindersScreen> createState() => _RemindersScreenState();
}

class _RemindersScreenState extends State<RemindersScreen> {
  int _salawat = 0;
  final Map<int, int?> _times = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _salawat = prefs.getInt('salawat_minutes') ?? 0;
      for (final id in [ReminderService.morningId, ReminderService.eveningId]) {
        _times[id] = prefs.getInt('azkar_time_$id');
      }
    });
  }

  Future<void> _apply(Future<void> Function() action) async {
    try {
      await action();
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر ضبط التذكير: $error')));
    }
    await _load();
  }

  Future<void> _custom() async {
    var text = '';
    final minutes = await showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('كل كم دقيقة؟'),
        content: TextField(keyboardType: TextInputType.number, autofocus: true, onChanged: (v) => text = v),
        actions: [
          FilledButton(onPressed: () => Navigator.pop(context, int.tryParse(text)), child: const Text('حفظ')),
        ],
      ),
    );
    if (minutes != null && minutes > 0) await _apply(() => ReminderService.setSalawat(minutes));
  }

  Widget _azkar(int id, String title, TimeOfDay fallback) {
    final saved = _times[id];
    final time = saved == null ? fallback : TimeOfDay(hour: saved ~/ 60, minute: saved % 60);
    return Card(
      child: SwitchListTile(
        title: Text(title),
        subtitle: TextButton(
          onPressed: () async {
            final picked = await showTimePicker(context: context, initialTime: time);
            if (picked != null) await _apply(() => ReminderService.setAzkar(id, picked.hour * 60 + picked.minute));
          },
          child: Text('الموعد: ${time.format(context)} (اضغط للتغيير)'),
        ),
        value: saved != null,
        onChanged: (on) => _apply(() => ReminderService.setAzkar(id, on ? time.hour * 60 + time.minute : null)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('التذكيرات')),
        body: ListView(padding: const EdgeInsets.all(12), children: [
          Card(
            child: Column(children: [
              SwitchListTile(
                title: const Text('التذكير بالصلاة على النبي ﷺ'),
                subtitle: Text(_salawat > 0 ? 'كل $_salawat دقيقة' : 'متوقف'),
                value: _salawat > 0,
                onChanged: (on) => _apply(() => ReminderService.setSalawat(on ? 15 : 0)),
              ),
              Wrap(spacing: 8, children: [
                for (final m in [1, 5, 10, 15, 30, 60])
                  ChoiceChip(
                    label: Text('$m د'),
                    selected: _salawat == m,
                    onSelected: (_) => _apply(() => ReminderService.setSalawat(m)),
                  ),
                ActionChip(label: const Text('مخصص'), onPressed: _custom),
              ]),
            ]),
          ),
          _azkar(ReminderService.morningId, 'أذكار الصباح', const TimeOfDay(hour: 6, minute: 30)),
          _azkar(ReminderService.eveningId, 'أذكار المساء', const TimeOfDay(hour: 17, minute: 0)),
          const Padding(
            padding: EdgeInsets.all(8),
            child: Text('اضغط على تنبيه الأذكار ليبدأ التسجيل. وضع عدم الإزعاج وتوفير البطارية قد يمنعان التنبيه أو يؤخرانه.'),
          ),
        ]),
      );
}
