import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Collapsible side bar that scrolls [controller] at an adjustable speed.
class AutoScrollPanel extends StatefulWidget {
  final ScrollController controller;

  const AutoScrollPanel({super.key, required this.controller});

  @override
  State<AutoScrollPanel> createState() => _AutoScrollPanelState();
}

class _AutoScrollPanelState extends State<AutoScrollPanel> with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  Duration _last = Duration.zero;
  double _speed = 25; // pixels per second
  double _offset = 0;
  bool _open = false;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      if (mounted) setState(() => _speed = p.getDouble('auto_scroll_speed') ?? 25);
    });
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _tick(Duration elapsed) {
    final seconds = (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    if (!widget.controller.hasClients) return;
    final position = widget.controller.position;
    // The reader dragged the page: carry on from where they left it.
    if ((position.pixels - _offset).abs() > 2) _offset = position.pixels;
    _offset += _speed * seconds;
    if (_offset >= position.maxScrollExtent) {
      widget.controller.jumpTo(position.maxScrollExtent);
      _toggle();
      return;
    }
    if (!position.isScrollingNotifier.value) widget.controller.jumpTo(_offset);
  }

  void _toggle() {
    setState(() {
      if (_ticker.isActive) {
        _ticker.stop();
      } else {
        _last = Duration.zero;
        _offset = widget.controller.hasClients ? widget.controller.offset : 0;
        _ticker.start();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      elevation: 3,
      borderRadius: BorderRadius.circular(24),
      color: Theme.of(context).colorScheme.surfaceContainerHighest.withOpacity(0.92),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        IconButton(
          tooltip: _open ? 'تصغير' : 'القراءة التلقائية',
          icon: Icon(_open ? Icons.close_fullscreen : Icons.swipe_vertical),
          onPressed: () => setState(() => _open = !_open),
        ),
        if (_open || _ticker.isActive)
          IconButton(icon: Icon(_ticker.isActive ? Icons.pause : Icons.play_arrow), onPressed: _toggle),
        if (_open) ...[
          SizedBox(
            height: 180,
            child: RotatedBox(
              quarterTurns: 3,
              child: Slider(
                min: 5,
                max: 120,
                value: _speed,
                onChanged: (v) => setState(() => _speed = v),
                onChangeEnd: (v) async => (await SharedPreferences.getInstance()).setDouble('auto_scroll_speed', v),
              ),
            ),
          ),
          Text('${_speed.round()}'),
          const SizedBox(height: 8),
        ],
      ]),
    );
  }
}
