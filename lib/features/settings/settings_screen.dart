import 'package:flutter/material.dart';

class SettingsScreen extends StatefulWidget {
  final String initialDriveLink;
  final bool isDark;
  final ValueChanged<bool> onToggleDark;
  final Future<void> Function(String link) onSyncDrive;
  final String? syncMessage;

  const SettingsScreen({
    super.key,
    required this.initialDriveLink,
    required this.isDark,
    required this.onToggleDark,
    required this.onSyncDrive,
    this.syncMessage,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final TextEditingController _controller;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialDriveLink);
  }

  @override
  void didUpdateWidget(covariant SettingsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialDriveLink != widget.initialDriveLink && _controller.text != widget.initialDriveLink) {
      _controller.text = widget.initialDriveLink;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _sync() async {
    FocusScope.of(context).unfocus();
    setState(() => _loading = true);
    try {
      await widget.onSyncDrive(_controller.text);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
      children: [
        Text('الإعدادات', style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 12),
        Card(
          child: SwitchListTile(
            secondary: const Icon(Icons.dark_mode_outlined),
            title: const Text('الوضع الليلي'),
            subtitle: const Text('تبديل مظهر التطبيق'),
            value: widget.isDark,
            onChanged: widget.onToggleDark,
          ),
        ),
        const SizedBox(height: 8),
        if (widget.syncMessage != null) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(widget.syncMessage!)),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('مزامنة اختيارية ومتقدمة', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                const Text('التطبيق يعمل بالإعدادات المدمجة دون رابط. استخدم المزامنة فقط إذا أردت استيراد إعدادات واجهة خارجية.'),
                const SizedBox(height: 14),
                TextField(
                  controller: _controller,
                  keyboardType: TextInputType.url,
                  textDirection: TextDirection.ltr,
                  decoration: const InputDecoration(
                    labelText: 'رابط أو ID ملف JSON في Google Drive',
                    hintText: 'https://drive.google.com/file/d/...',
                    prefixIcon: Icon(Icons.link),
                  ),
                ),
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: _loading ? null : _sync,
                  icon: _loading
                      ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.sync),
                  label: Text(_loading ? 'جاري المزامنة...' : 'مزامنة الواجهات'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
