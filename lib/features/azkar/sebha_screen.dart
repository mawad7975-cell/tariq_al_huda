import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SebhaScreen extends StatefulWidget {
  const SebhaScreen({super.key});

  @override
  State<SebhaScreen> createState() => _SebhaScreenState();
}

class _SebhaScreenState extends State<SebhaScreen> {
  int _counter = 0;

  @override
  void initState() {
    super.initState();
    _loadCounter();
  }

  Future<void> _loadCounter() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() => _counter = prefs.getInt('sebha_count') ?? 0);
  }

  Future<void> _increment() async {
    setState(() => _counter++);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('sebha_count', _counter);
  }

  Future<void> _reset() async {
    setState(() => _counter = 0);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('sebha_count', 0);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text('العدد', style: Theme.of(context).textTheme.headlineSmall),
        Text('$_counter', style: const TextStyle(fontSize: 64, fontWeight: FontWeight.bold)),
        const SizedBox(height: 30),
        FloatingActionButton.large(
          onPressed: _increment,
          child: const Icon(Icons.add, size: 40),
        ),
        const SizedBox(height: 20),
        TextButton(onPressed: _reset, child: const Text('تصفير العداد')),
      ],
    );
  }
}
