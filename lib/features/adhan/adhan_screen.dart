import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/services/adhan_notification_service.dart';
import '../azkar/azkar_categories_screen.dart';
import '../azkar/azkar_data.dart';
import '../qibla/qibla_compass_screen.dart';
import '../quran/quran_screen.dart';

/// Full screen shown at prayer time.
class AdhanScreen extends StatefulWidget {
  final String prayer;
  final DateTime time;
  final int notificationId;

  const AdhanScreen({super.key, required this.prayer, required this.time, required this.notificationId});

  @override
  State<AdhanScreen> createState() => _AdhanScreenState();
}

class _AdhanScreenState extends State<AdhanScreen> {
  static const _iqamaMinutes = {'الفجر': 20, 'الظهر': 15, 'العصر': 15, 'المغرب': 10, 'العشاء': 15};
  late final Timer _timer;
  bool _silenced = false;

  Duration get _total => Duration(minutes: _iqamaMinutes[widget.prayer] ?? 15);

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  /// Cancelling the notification stops the adhan sound.
  Future<void> _silence() async {
    await AdhanNotificationService.instance.stop(widget.notificationId);
    if (mounted) setState(() => _silenced = true);
  }

  Future<void> _open(Widget screen) async {
    await _silence();
    if (!mounted) return;
    await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => screen));
  }

  Future<void> _openAzkar() async {
    final category = (await loadAzkar()).firstWhere((c) => c.title.contains('بعد السلام من الصلاة'));
    await _open(AzkarDetailScreen(category: category));
  }

  Widget _wrap(String title, Widget body) => Scaffold(appBar: AppBar(title: Text(title)), body: body);

  @override
  Widget build(BuildContext context) {
    var left = widget.time.add(_total).difference(DateTime.now());
    if (left.isNegative) left = Duration.zero;
    if (left > _total) left = _total;
    final clock = '${left.inMinutes.toString().padLeft(2, '0')}:${(left.inSeconds % 60).toString().padLeft(2, '0')}';
    const white = Colors.white;
    final outlined = OutlinedButton.styleFrom(
      foregroundColor: white,
      side: const BorderSide(color: white),
      padding: const EdgeInsets.symmetric(vertical: 12),
    );
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF2B2E63), Color(0xFFB9839B), Color(0xFFF0B27A), Color(0xFF12383F)],
            stops: [0, 0.4, 0.6, 1],
          ),
        ),
        child: Stack(children: [
          const Positioned.fill(child: CustomPaint(painter: _MosquePainter())),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(children: [
                Row(children: [
                  IconButton(
                    tooltip: 'إيقاف الصوت',
                    color: white,
                    onPressed: _silence,
                    icon: Icon(_silenced ? Icons.notifications_off : Icons.volume_off),
                  ),
                  const Spacer(),
                  IconButton(
                    tooltip: 'إغلاق',
                    color: white,
                    onPressed: () async {
                      await _silence();
                      if (context.mounted) Navigator.pop(context);
                    },
                    icon: const Icon(Icons.close),
                  ),
                ]),
                const Text('الله أكبر', style: TextStyle(fontFamily: 'AmiriQuran', fontSize: 64, color: white)),
                Text('حان وقت صلاة ${widget.prayer}', style: const TextStyle(fontSize: 22, color: white)),
                const Spacer(),
                SizedBox.square(
                  dimension: 150,
                  child: Stack(fit: StackFit.expand, children: [
                    CircularProgressIndicator(
                      value: left.inSeconds / _total.inSeconds,
                      strokeWidth: 6,
                      color: const Color(0xFF6FE0C2),
                      backgroundColor: Colors.white24,
                    ),
                    Center(
                      child: Text(
                        left == Duration.zero ? 'أقم الصلاة' : 'الإقامة بعد\n$clock',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 22, color: white),
                      ),
                    ),
                  ]),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF1E9E84),
                      foregroundColor: white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    onPressed: _openAzkar,
                    child: const Text('أذكار الصلاة', style: TextStyle(fontSize: 20)),
                  ),
                ),
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: outlined,
                      onPressed: () => _open(const QiblaCompassScreen()),
                      icon: const Icon(Icons.explore),
                      label: const Text('القبلة'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      style: outlined,
                      onPressed: () => _open(_wrap('القرآن الكريم', const QuranScreen(sourceUrl: ''))),
                      icon: const Icon(Icons.menu_book),
                      label: const Text('القرآن'),
                    ),
                  ),
                ]),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}

/// Simple mosque silhouette, drawn so no picture rights are needed.
class _MosquePainter extends CustomPainter {
  const _MosquePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, base = size.height * 0.64;
    final paint = Paint()..color = const Color(0xFF232650);
    void dome(double x, double y, double r) {
      canvas.drawArc(Rect.fromCircle(center: Offset(x, y), radius: r), 3.14159, 3.14159, true, paint);
      canvas.drawRect(Rect.fromLTWH(x - 1.5, y - r - 14, 3, 15), paint);
    }

    canvas.drawRect(Rect.fromLTRB(w * 0.2, base - w * 0.14, w * 0.8, base), paint);
    dome(w * 0.5, base - w * 0.14, w * 0.17);
    dome(w * 0.28, base - w * 0.14, w * 0.07);
    dome(w * 0.72, base - w * 0.14, w * 0.07);
    for (final x in [w * 0.12, w * 0.88]) {
      canvas.drawRect(Rect.fromLTRB(x - w * 0.018, base - w * 0.52, x + w * 0.018, base), paint);
      canvas.drawRect(Rect.fromLTRB(x - w * 0.035, base - w * 0.38, x + w * 0.035, base - w * 0.36), paint);
      canvas.drawPath(
        Path()
          ..moveTo(x - w * 0.025, base - w * 0.52)
          ..lineTo(x, base - w * 0.62)
          ..lineTo(x + w * 0.025, base - w * 0.52),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
