import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/paginated.dart';
import '../../../core/providers.dart';
import '../../../core/utils/dates.dart';

class ContentCategory {
  const ContentCategory({
    required this.name,
    required this.slug,
    this.description,
    this.sortOrder = 0,
    this.isActive = true,
    this.contentsCount,
  });

  final String name;
  final String slug;
  final String? description;
  final int sortOrder;
  final bool isActive;
  final int? contentsCount;

  factory ContentCategory.fromJson(Json json) => ContentCategory(
    name: json['name'] as String? ?? '',
    slug: json['slug'] as String? ?? '',
    description: json['description'] as String?,
    sortOrder: (json['sort_order'] as num?)?.toInt() ?? 0,
    isActive: json['is_active'] != false,
    contentsCount: (json['contents_count'] as num?)?.toInt(),
  );
}

class EducationalContent {
  const EducationalContent({
    required this.uuid,
    required this.title,
    required this.slug,
    required this.summary,
    this.body,
    this.sourceReference,
    this.readingTimeMinutes,
    this.categoryName,
    this.categorySlug,
    this.coverUrl,
    this.publishedAt,
    this.statusValue,
    this.statusLabel,
    this.updatedAt,
  });

  final String uuid;
  final String title;
  final String slug;
  final String summary;
  final String? body;
  final String? sourceReference;
  final int? readingTimeMinutes;
  final String? categoryName;
  final String? categorySlug;
  final String? coverUrl;
  final DateTime? publishedAt;
  final String? statusValue;
  final String? statusLabel;
  final DateTime? updatedAt;

  String get readingLabel =>
      readingTimeMinutes == null ? '' : '$readingTimeMinutes min de leitura';

  factory EducationalContent.fromJson(Json json) {
    final category = json['category'] is Map
        ? Map<String, dynamic>.from(json['category'] as Map)
        : null;
    final status = json['status'] is Map
        ? Map<String, dynamic>.from(json['status'] as Map)
        : null;
    return EducationalContent(
      uuid: json['uuid'] as String,
      title: json['title'] as String? ?? '',
      slug: json['slug'] as String? ?? '',
      summary: json['summary'] as String? ?? '',
      body: json['body'] as String?,
      sourceReference: json['source_reference'] as String?,
      readingTimeMinutes: (json['reading_time_minutes'] as num?)?.toInt(),
      categoryName: category?['name'] as String?,
      categorySlug: category?['slug'] as String?,
      coverUrl: json['cover_url'] as String?,
      publishedAt: Dates.parse(json['published_at']),
      statusValue: status?['value'] as String?,
      statusLabel: status?['label'] as String?,
      updatedAt: Dates.parse(json['updated_at']),
    );
  }
}

class ContentRepository {
  ContentRepository(this._api);

  final ApiClient _api;

  Future<List<ContentCategory>> categories() async =>
      parseList(await _api.get('content-categories'), ContentCategory.fromJson);

  Future<Paginated<EducationalContent>> contents({
    String? category,
    String? search,
    int page = 1,
  }) async => Paginated.fromJson(
    await _api.get(
      'educational-contents',
      query: {'category': category, 'search': search, 'page': page},
    ),
    EducationalContent.fromJson,
  );

  Future<EducationalContent> content(String slug) async =>
      EducationalContent.fromJson(
        dataOf(await _api.get('educational-contents/$slug')),
      );
}

final contentRepositoryProvider = Provider<ContentRepository>(
  (ref) => ContentRepository(ref.watch(apiClientProvider)),
);

final contentCategoriesProvider =
    FutureProvider.autoDispose<List<ContentCategory>>(
      (ref) => ref.watch(contentRepositoryProvider).categories(),
    );

final contentDetailProvider = FutureProvider.autoDispose
    .family<EducationalContent, String>(
      (ref, slug) => ref.watch(contentRepositoryProvider).content(slug),
    );
