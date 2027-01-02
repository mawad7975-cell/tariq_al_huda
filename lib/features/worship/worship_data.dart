import 'dart:convert';

import 'package:flutter/services.dart';

class WorshipStep {
  final int step;
  final String title;
  final String description;
  final String dhikr;
  final String audioText;
  final String image;

  const WorshipStep({
    required this.step,
    required this.title,
    required this.description,
    required this.dhikr,
    required this.audioText,
    required this.image,
  });

  factory WorshipStep.fromJson(Map<String, dynamic> json) => WorshipStep(
        step: (json['step'] as num).toInt(),
        title: json['title'] as String,
        description: json['description'] as String,
        dhikr: (json['dhikr'] as String?) ?? '',
        audioText: json['audioText'] as String,
        image: json['image'] as String,
      );
}

class PrayerRakahInfo {
  final String name;
  final int fard;
  final int sunnahBefore;
  final int sunnahAfter;

  const PrayerRakahInfo({
    required this.name,
    required this.fard,
    required this.sunnahBefore,
    required this.sunnahAfter,
  });

  factory PrayerRakahInfo.fromJson(Map<String, dynamic> json) => PrayerRakahInfo(
        name: json['name'] as String,
        fard: (json['fard'] as num).toInt(),
        sunnahBefore: (json['sunnahBefore'] as num).toInt(),
        sunnahAfter: (json['sunnahAfter'] as num).toInt(),
      );
}

class WorshipGuide {
  final String title;
  final String note;
  final List<WorshipStep> steps;
  final List<PrayerRakahInfo> rakahs;
  final List<String> pillars;

  const WorshipGuide({
    required this.title,
    required this.note,
    required this.steps,
    this.rakahs = const [],
    this.pillars = const [],
  });
}

Future<WorshipGuide> loadWuduGuide() async {
  final raw = await rootBundle.loadString('assets/worship/wudu/steps.json');
  final data = jsonDecode(raw) as Map<String, dynamic>;
  return WorshipGuide(
    title: data['title'] as String,
    note: data['note'] as String,
    steps: [for (final s in data['steps'] as List) WorshipStep.fromJson(s as Map<String, dynamic>)],
  );
}

Future<WorshipGuide> loadPrayerGuide() async {
  final raw = await rootBundle.loadString('assets/worship/prayer/steps.json');
  final data = jsonDecode(raw) as Map<String, dynamic>;
  return WorshipGuide(
    title: data['title'] as String,
    note: data['note'] as String,
    rakahs: [for (final r in data['rakahs'] as List) PrayerRakahInfo.fromJson(r as Map<String, dynamic>)],
    pillars: (data['pillars'] as List).cast<String>(),
    steps: [for (final s in data['steps'] as List) WorshipStep.fromJson(s as Map<String, dynamic>)],
  );
}

/// Verifies all bundled worship JSONs and step diagram assets exist and load offline.
Future<bool> verifyWorshipAssets() async {
  final wudu = await loadWuduGuide();
  final prayer = await loadPrayerGuide();
  for (final s in [...wudu.steps, ...prayer.steps]) {
    final data = await rootBundle.load(s.image);
    if (data.lengthInBytes == 0) return false;
  }
  return wudu.steps.isNotEmpty && prayer.steps.isNotEmpty;
}
