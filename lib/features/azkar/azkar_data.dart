import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

class AzkarItem {
  final String text;
  final int count;

  const AzkarItem({required this.text, required this.count});
}

class AzkarCategory {
  final String title;
  final List<AzkarItem> items;
  final String? audio;

  const AzkarCategory({required this.title, required this.items, this.audio});

  String? get audioUrl => audio == null || audio!.isEmpty
      ? null
      : 'https://raw.githubusercontent.com/rn0x/Adhkar-json/main$audio';
}

class AzkarGroup {
  final String id;
  final String title;
  final IconData icon;
  final List<AzkarCategory> categories;

  const AzkarGroup({
    required this.id,
    required this.title,
    required this.icon,
    required this.categories,
  });

  List<AzkarCategory> get audioCategories =>
      categories.where((c) => c.audioUrl != null).toList();
}

/// Hisn al-Muslim (rn0x/Adhkar-json) plus supplications quoted from the Quran.
Future<List<AzkarCategory>> loadAzkar() async {
  final data = jsonDecode(await rootBundle.loadString('assets/azkar.json')) as List;
  return [
    for (final c in data)
      AzkarCategory(
        title: c['title'] as String,
        audio: c['audio'] as String?,
        items: [
          for (final i in c['items'] as List)
            AzkarItem(text: i['text'] as String, count: i['count'] as int),
        ],
      ),
  ];
}

String _classifyGroupId(String title) {
  if (RegExp(r'الصباح|المساء|النوم|الاستيقاظ|الفزع|الرؤيا|الحلم|تقلب').hasMatch(title)) {
    return 'daily';
  }
  if (RegExp(r'الصلاة|الوضوء|المسجد|الآذان|الأذان|الاستفتاح|الركوع|السجود|التشهد|الوتر|الاستخارة|القنوت|الجلسة').hasMatch(title)) {
    return 'prayer';
  }
  if (RegExp(r'المنزل|الخلاء|الثوب|الطعام|الضيف|السفر|الركوب|الدابة|السوق|المجلس|البلد').hasMatch(title)) {
    return 'home_travel';
  }
  if (RegExp(r'الهم|الحزن|الكرب|المرض|المريض|المصيبة|الدين|الغضب|العدو|السلطان|الشيطان|الوسوسة|الميت|التعزية|القبر|الجنازة').hasMatch(title)) {
    return 'relief';
  }
  if (RegExp(r'قرآنية|الاستغفار|التسبيح|النبي|دعاء|أدعية').hasMatch(title)) {
    return 'duas';
  }
  return 'occasions';
}

List<AzkarGroup> groupAzkarCategories(List<AzkarCategory> categories) {
  const defs = [
    ('daily', 'أذكار اليوم والليلة', Icons.wb_sunny_outlined),
    ('prayer', 'أذكار الصلاة والطهارة', Icons.mosque_outlined),
    ('home_travel', 'أذكار المنزل والسفر والطعام', Icons.home_outlined),
    ('relief', 'أذكار الهم والكرب والمرض', Icons.favorite_border),
    ('duas', 'الأدعية القرآنية والنبوية', Icons.volunteer_activism_outlined),
    ('occasions', 'أذكار المناسبات والعبادات', Icons.auto_awesome_outlined),
  ];

  final buckets = <String, List<AzkarCategory>>{
    for (final d in defs) d.$1: [],
  };
  for (final c in categories) {
    buckets[_classifyGroupId(c.title)]!.add(c);
  }
  return [
    for (final d in defs)
      if (buckets[d.$1]!.isNotEmpty)
        AzkarGroup(id: d.$1, title: d.$2, icon: d.$3, categories: buckets[d.$1]!),
  ];
}

Future<File?> azkarLocalAudioFile(AzkarCategory category) async {
  final raw = category.audio;
  if (raw == null || raw.isEmpty) return null;
  final dir = await getApplicationDocumentsDirectory();
  final name = raw.split('/').last;
  return File('${dir.path}/azkar_audio/$name');
}

Future<bool> isAzkarAudioDownloaded(AzkarCategory category) async {
  final file = await azkarLocalAudioFile(category);
  return file != null && await file.exists();
}

Future<File> ensureAzkarAudioFile(AzkarCategory category) async {
  final url = category.audioUrl;
  final file = await azkarLocalAudioFile(category);
  if (url == null || file == null) {
    throw StateError('لا يوجد تسجيل صوتي لهذا القسم');
  }
  if (await file.exists()) return file;
  await file.parent.create(recursive: true);
  final response = await http.get(Uri.parse(url)).timeout(const Duration(minutes: 2));
  if (response.statusCode != 200) {
    throw StateError('HTTP ${response.statusCode}');
  }
  final part = File('${file.path}.part');
  await part.writeAsBytes(response.bodyBytes);
  return await part.rename(file.path);
}

Future<void> downloadAzkarGroupAudio(
  List<AzkarCategory> categories, {
  void Function(int done, int total)? onProgress,
}) async {
  final targets = categories.where((c) => c.audioUrl != null).toList();
  for (var i = 0; i < targets.length; i++) {
    await ensureAzkarAudioFile(targets[i]);
    onProgress?.call(i + 1, targets.length);
  }
}
