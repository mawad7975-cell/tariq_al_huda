import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

class ContentPackage {
  final String id, title, version, sizeLabel, description, downloadUrl;
  final Map<String, dynamic> content;
  const ContentPackage({required this.id, required this.title, required this.version,
    required this.sizeLabel, required this.description, required this.downloadUrl, required this.content});
  factory ContentPackage.fromJson(Map<String, dynamic> json) => ContentPackage(
    id: json['id']?.toString() ?? '',
    title: json['title']?.toString() ?? '',
    version: json['version']?.toString() ?? '1.0.0',
    sizeLabel: json['sizeLabel']?.toString() ?? 'غير محدد',
    description: json['description']?.toString() ?? '',
    downloadUrl: json['downloadUrl']?.toString() ?? '',
    content: Map<String, dynamic>.from(json['content'] as Map? ?? {}),
  );
}

class ContentPackageService {
  Future<File> _file(String id) async { final dir = await getApplicationDocumentsDirectory(); final folder = Directory('${dir.path}/content_packages'); if (!await folder.exists()) await folder.create(recursive: true); return File('${folder.path}/$id.json'); }
  final http.Client _client;
  ContentPackageService({http.Client? client}) : _client = client ?? http.Client();

  Future<List<ContentPackage>> catalog() async {
    final raw = await rootBundle.loadString('assets/content_packages.json');
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    return (decoded['packages'] as List).map((e) => ContentPackage.fromJson(Map<String, dynamic>.from(e))).toList();
  }

  Future<Map<String, dynamic>?> installed(String id) async {
    final file = await _file(id);
    if (!await file.exists()) return null;
    try { 
      final data = Map<String, dynamic>.from(jsonDecode(await file.readAsString()) as Map);
      final content = data['content'];
      if (content is! Map || content.isEmpty) return null;
      return data;
    } catch (_) { return null; }
  }

  Future<bool> isPackageInstalled(String packageId) async {
    final record = await installed(packageId);
    if (record != null) return true;
    // Check fallback in catalog / assets if embedded
    try {
      final packages = await catalog();
      final match = packages.firstWhere((p) => p.id == packageId, orElse: () => const ContentPackage(id: '', title: '', version: '', sizeLabel: '', description: '', downloadUrl: '', content: {}));
      if (match.id.isNotEmpty && match.downloadUrl.trim().isEmpty && match.content.isNotEmpty) {
        return true;
      }
    } catch (_) {}
    return false;
  }

  Future<Map<String, dynamic>?> loadInstalledPackageContent(String packageId) async {
    final record = await installed(packageId);
    if (record != null && record['content'] is Map) {
      return Map<String, dynamic>.from(record['content'] as Map);
    }
    // Fallback to bundled assets content if present and downloadUrl is empty
    try {
      final packages = await catalog();
      final match = packages.firstWhere((p) => p.id == packageId, orElse: () => const ContentPackage(id: '', title: '', version: '', sizeLabel: '', description: '', downloadUrl: '', content: {}));
      if (match.id.isNotEmpty && match.downloadUrl.trim().isEmpty && match.content.isNotEmpty) {
        return match.content;
      }
    } catch (_) {}
    return null;
  }

  Future<void> install(ContentPackage package, {void Function(double)? onProgress}) async {
    Map<String, dynamic> content = package.content;
    if (package.downloadUrl.trim().isNotEmpty) {
      final request = http.Request('GET', Uri.parse(package.downloadUrl.trim()));
      final response = await _client.send(request).timeout(const Duration(seconds: 45));
      if (response.statusCode != 200) throw Exception('فشل التنزيل (${response.statusCode})');
      final bytes = <int>[];
      final total = response.contentLength ?? 0;
      var received = 0;
      await for (final chunk in response.stream) {
        bytes.addAll(chunk); received += chunk.length;
        if (total > 0) onProgress?.call(received / total);
      }
      final decoded = jsonDecode(utf8.decode(bytes));
      if (decoded is! Map<String, dynamic>) throw const FormatException('ملف الحزمة غير صالح');
      content = decoded;
    }
    final record = {'version': package.version, 'installedAt': DateTime.now().toIso8601String(), 'content': content};
    final file = await _file(package.id);
    await file.writeAsString(jsonEncode(record), flush: true);
    onProgress?.call(1);
  }
  Future<void> uninstall(String id) async {
    final file = await _file(id);
    if (await file.exists()) await file.delete();
  }
}
