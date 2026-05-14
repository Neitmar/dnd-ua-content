import 'dart:convert';
import 'package:http/http.dart' as http;

// URL manifest.json у репо dnd-ua-content
const String _manifestUrl =
    'https://raw.githubusercontent.com/Neitmar/dnd-ua-content/main/manifest.json';

/// Модель однієї категорії з manifest.json
class ContentCategory {
  final String id;
  final String name;
  final String dataUrl;
  final String description;
  final int? sizeKb;

  const ContentCategory({
    required this.id,
    required this.name,
    required this.dataUrl,
    required this.description,
    this.sizeKb,
  });

  factory ContentCategory.fromJson(Map<String, dynamic> json) {
    return ContentCategory(
      id: json['id'] as String,
      name: json['name'] as String,
      dataUrl: json['data_url'] as String,
      description: json['description'] as String,
      sizeKb: json['size_kb'] as int?,
    );
  }
}

/// Модель manifest.json
class ContentManifest {
  final String version;
  final String updatedAt;
  final List<ContentCategory> categories;

  const ContentManifest({
    required this.version,
    required this.updatedAt,
    required this.categories,
  });

  factory ContentManifest.fromJson(Map<String, dynamic> json) {
    return ContentManifest(
      version: json['version'] as String,
      updatedAt: json['updated_at'] as String? ?? '',
      categories: (json['categories'] as List)
          .map((c) => ContentCategory.fromJson(c as Map<String, dynamic>))
          .toList(),
    );
  }
}

/// Сервіс для ліниво завантаження контент-паків із GitHub
class ContentLoader {
  ContentLoader._();
  static final ContentLoader instance = ContentLoader._();

  ContentManifest? _manifest;

  // Кеш завантажених категорій: id → список елементів
  final Map<String, List<Map<String, dynamic>>> _cache = {};

  /// Завантажити manifest.json (якщо ще не завантажений)
  Future<ContentManifest> fetchManifest({bool forceRefresh = false}) async {
    if (_manifest != null && !forceRefresh) return _manifest!;

    final response = await http.get(Uri.parse(_manifestUrl));
    if (response.statusCode != 200) {
      throw Exception(
          'Не вдалося завантажити manifest: ${response.statusCode}');
    }

    final json = jsonDecode(response.body) as Map<String, dynamic>;
    _manifest = ContentManifest.fromJson(json);
    return _manifest!;
  }

  /// Завантажити дані конкретної категорії за її id (з кешем)
  ///
  /// Приклад:
  /// ```dart
  /// final weapons = await ContentLoader.instance.fetchCategory('weapons');
  /// ```
  Future<List<Map<String, dynamic>>> fetchCategory(
    String categoryId, {
    bool forceRefresh = false,
  }) async {
    if (_cache.containsKey(categoryId) && !forceRefresh) {
      return _cache[categoryId]!;
    }

    final manifest = await fetchManifest();
    final category = manifest.categories.firstWhere(
      (c) => c.id == categoryId,
      orElse: () => throw Exception('Категорія "$categoryId" не знайдена'),
    );

    final response = await http.get(Uri.parse(category.dataUrl));
    if (response.statusCode != 200) {
      throw Exception(
          'Не вдалося завантажити "$categoryId": ${response.statusCode}');
    }

    final json = jsonDecode(response.body) as Map<String, dynamic>;
    final items = (json['items'] as List)
        .map((e) => e as Map<String, dynamic>)
        .toList();

    _cache[categoryId] = items;
    return items;
  }

  /// Очистити кеш (наприклад, після оновлення контенту)
  void clearCache() => _cache.clear();
}
