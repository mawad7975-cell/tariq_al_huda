class UiManifest {
  final String appName;
  final int primaryColorHex;
  final List<String> menuItems;
  final String quranSourceUrl;
  final String azkarSourceUrl;
  final String librarySourceUrl;

  const UiManifest({
    required this.appName,
    required this.primaryColorHex,
    required this.menuItems,
    required this.quranSourceUrl,
    required this.azkarSourceUrl,
    required this.librarySourceUrl,
  });

  factory UiManifest.fromJson(Map<String, dynamic> json) {
    final rawItems = json['menuItems'];
    final items = rawItems is List
        ? rawItems.map((item) => item.toString()).where((item) => item.isNotEmpty).toList()
        : <String>[];

    return UiManifest(
      appName: _stringValue(json['appName'], 'طريق الهدى'),
      primaryColorHex: _parseColor(json['primaryColorHex']),
      menuItems: items.isEmpty
          ? const ['القرآن الكريم', 'الأذكار اليومية', 'المكتبة الإسلامية', 'الإعدادات']
          : items,
      quranSourceUrl: _stringValue(json['quranSourceUrl']),
      azkarSourceUrl: _stringValue(json['azkarSourceUrl']),
      librarySourceUrl: _stringValue(json['librarySourceUrl']),
    );
  }

  Map<String, dynamic> toJson() => {
        'appName': appName,
        'primaryColorHex': '#${primaryColorHex.toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}',
        'menuItems': menuItems,
        'quranSourceUrl': quranSourceUrl,
        'azkarSourceUrl': azkarSourceUrl,
        'librarySourceUrl': librarySourceUrl,
      };

  static String _stringValue(dynamic value, [String fallback = '']) {
    final text = value?.toString().trim() ?? '';
    return text.isEmpty ? fallback : text;
  }

  static int _parseColor(dynamic value) {
    final raw = _stringValue(value, '0xFF1B5E20').replaceAll('#', '');
    final normalized = raw.startsWith('0x') || raw.startsWith('0X') ? raw.substring(2) : raw;
    final withAlpha = normalized.length == 6 ? 'FF$normalized' : normalized;
    return int.tryParse(withAlpha, radix: 16) ?? 0xFF1B5E20;
  }
}
