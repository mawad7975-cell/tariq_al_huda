import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../models/ui_manifest.dart';

class DriveUiLoader {
  const DriveUiLoader();

  /// يحوّل رابط Google Drive أو معرّف الملف إلى رابط تنزيل مباشر.
  static String toDirectDownloadUrl(String shareOrFileId) {
    final trimmed = shareOrFileId.trim();
    if (trimmed.isEmpty) return '';

    final pathMatch = RegExp(r'/d/([a-zA-Z0-9_-]+)').firstMatch(trimmed);
    final queryMatch = RegExp(r'[?&]id=([a-zA-Z0-9_-]+)').firstMatch(trimmed);
    final id = pathMatch?.group(1) ?? queryMatch?.group(1) ?? trimmed;

    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      if (trimmed.contains('drive.google.com') || trimmed.contains('docs.google.com')) {
        return 'https://drive.google.com/uc?export=download&id=$id';
      }
      return trimmed;
    }
    return 'https://drive.google.com/uc?export=download&id=$id';
  }

  Future<UiManifest> fetchManifest(String driveLinkOrId) async {
    final directUrl = toDirectDownloadUrl(driveLinkOrId);
    if (directUrl.isEmpty) throw const FormatException('أدخل رابط أو معرّف ملف JSON');

    final response = await http
        .get(Uri.parse(directUrl), headers: {'Accept': 'application/json'})
        .timeout(const Duration(seconds: 15));

    if (response.statusCode != 200) {
      throw Exception('فشل تحميل ملف الواجهات (${response.statusCode})');
    }

    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('صيغة ملف JSON غير صالحة');
    }
    return UiManifest.fromJson(decoded);
  }
}
