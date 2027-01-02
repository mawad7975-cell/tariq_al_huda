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

/// Classifies a category into either Azkar (daily/ritual remembrances) or Duas (pure supplications).
bool isPureDuaCategory(String title) {
  return RegExp(
    r'أدعية قرآنية|الاستغفار|قنوت|الاستخارة|الهم|الحزن|الكرب|المريض|المصيبة|الميت|التعزية|القبر|الدين|الغضب|العدو|السلطان|الشيطان|الوسوسة|مبتلى|الشرك|استصعب|الاستسقاء|الاستصحاء|جوامع',
  ).hasMatch(title);
}

String _classifyGroupId(String title, {required bool duas}) {
  if (duas) {
    if (RegExp(r'قرآنية|الاستغفار').hasMatch(title)) {
      return 'duas_quran_istighfar';
    }
    if (RegExp(r'الهم|الحزن|الكرب|المريض|المصيبة|الميت|التعزية|القبر|الدين|الغضب|العدو|السلطان|الشيطان|الوسوسة|مبتلى|استصعب').hasMatch(title)) {
      return 'duas_relief';
    }
    return 'duas_general';
  }

  if (RegExp(r'الصباح|المساء|النوم|الاستيقاظ|الفزع|الرؤيا|الحلم|تقلب').hasMatch(title)) {
    return 'azkar_daily';
  }
  if (RegExp(r'الصلاة|الوضوء|المسجد|الآذان|الأذان|الاستفتاح|الركوع|السجود|التشهد|الوتر|الجلسة').hasMatch(title)) {
    return 'azkar_prayer';
  }
  if (RegExp(r'المنزل|الخلاء|الثوب|الطعام|الضيف|السفر|الركوب|الدابة|السوق|المجلس|البلد|القرية').hasMatch(title)) {
    return 'azkar_home_travel';
  }
  return 'azkar_occasions';
}

List<AzkarGroup> groupAzkarCategories(List<AzkarCategory> categories, {bool? duas}) {
  final azkarDefs = [
    ('azkar_daily', 'أذكار اليوم والليلة', Icons.wb_sunny_outlined),
    ('azkar_prayer', 'أذكار الصلاة والطهارة', Icons.mosque_outlined),
    ('azkar_home_travel', 'أذكار المنزل والسفر والطعام', Icons.home_outlined),
    ('azkar_occasions', 'أذكار المناسبات والعبادات', Icons.auto_awesome_outlined),
  ];
  final duaDefs = [
    ('duas_quran_istighfar', 'الأدعية القرآنية والاستغفار', Icons.menu_book_outlined),
    ('duas_relief', 'أدعية الهم والكرب والمرض', Icons.favorite_border),
    ('duas_general', 'أدعية الاستخارة والقنوت والمناسبات', Icons.volunteer_activism_outlined),
  ];

  if (duas != null) {
    final defs = duas ? duaDefs : azkarDefs;
    final buckets = <String, List<AzkarCategory>>{
      for (final d in defs) d.$1: [],
    };
    for (final c in categories) {
      buckets[_classifyGroupId(c.title, duas: duas)]!.add(c);
    }
    return [
      for (final d in defs)
        if (buckets[d.$1]!.isNotEmpty)
          AzkarGroup(id: d.$1, title: d.$2, icon: d.$3, categories: buckets[d.$1]!),
    ];
  }

  // Combined grouping when called without tab filter.
  final azkarCats = categories.where((c) => !isPureDuaCategory(c.title)).toList();
  final duaCats = categories.where((c) => isPureDuaCategory(c.title)).toList();
  return [
    ...groupAzkarCategories(azkarCats, duas: false),
    ...groupAzkarCategories(duaCats, duas: true),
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
