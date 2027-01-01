import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

/// Download once, then play from disk without internet.
class DownloadCache {
  const DownloadCache._();

  static Future<File> file(String folder, String name) async {
    final root = await getApplicationDocumentsDirectory();
    return File('${root.path}/$folder/$name');
  }

  static Future<File> fetch(Uri url, String folder, String name, {void Function(double)? onProgress}) async {
    final target = await file(folder, name);
    if (await target.exists()) return target;
    await target.parent.create(recursive: true);
    final partial = File('${target.path}.part');
    final client = http.Client();
    try {
      final response = await client.send(http.Request('GET', url)).timeout(const Duration(seconds: 60));
      if (response.statusCode != 200) throw StateError('خطأ من الخادم ${response.statusCode}');
      final total = response.contentLength ?? 0;
      var received = 0;
      final sink = partial.openWrite();
      try {
        await for (final chunk in response.stream.timeout(const Duration(seconds: 60))) {
          sink.add(chunk);
          received += chunk.length;
          if (total > 0) onProgress?.call(received / total);
        }
      } finally {
        await sink.close();
      }
      // A cut connection must not leave a half file that looks complete.
      if (total > 0 && received < total) throw StateError('التحميل لم يكتمل');
      return await partial.rename(target.path);
    } finally {
      if (await partial.exists()) await partial.delete();
      client.close();
    }
  }
}
