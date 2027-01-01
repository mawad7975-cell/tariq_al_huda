import 'dart:convert';

import 'package:flutter/services.dart';

class AzkarItem {
  final String text;
  final int count;

  const AzkarItem({required this.text, required this.count});
}

class AzkarCategory {
  final String title;
  final List<AzkarItem> items;
  final String? audio;
  final String group;
  final bool isDua;

  const AzkarCategory({required this.title, required this.items, required this.group, required this.isDua, this.audio});
}

/// Hisn al-Muslim (rn0x/Adhkar-json) plus supplications quoted from the Quran.
Future<List<AzkarCategory>> loadAzkar() async {
  final data = jsonDecode(await rootBundle.loadString('assets/azkar.json')) as List;
  return [
    for (final c in data)
      AzkarCategory(title: c['title'] as String, audio: c['audio'] as String?, group: c['group'] as String, isDua: c['dua'] as bool, items: [
        for (final i in c['items'] as List) AzkarItem(text: i['text'] as String, count: i['count'] as int),
      ]),
  ];
}
