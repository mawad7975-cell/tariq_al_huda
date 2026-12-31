import 'package:flutter/material.dart';

class QiblaCompassScreen extends StatefulWidget {
  const QiblaCompassScreen({super.key});

  @override
  State<QiblaCompassScreen> createState() => _QiblaCompassScreenState();
}

class _QiblaCompassScreenState extends State<QiblaCompassScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("بوصلة القبلة")),
      body: const Center(
        child: Text("يرجى التأكد من توفر حساس المغناطيسية في هاتفك"),
      ),
    );
  }
}
