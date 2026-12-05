import 'api_client.dart';

/// Página de uma lista paginada do Laravel (`data` + `meta`).
class Paginated<T> {
  const Paginated({
    required this.items,
    required this.currentPage,
    required this.lastPage,
    required this.total,
  });

  final List<T> items;
  final int currentPage;
  final int lastPage;
  final int total;

  bool get hasMore => currentPage < lastPage;

  factory Paginated.fromJson(Json json, T Function(Json) parse) {
    final data = (json['data'] as List? ?? const [])
        .map((e) => parse(Map<String, dynamic>.from(e as Map)))
        .toList();
    final meta = json['meta'] is Map
        ? Map<String, dynamic>.from(json['meta'] as Map)
        : const <String, dynamic>{};
    return Paginated(
      items: data,
      currentPage: (meta['current_page'] as num?)?.toInt() ?? 1,
      lastPage: (meta['last_page'] as num?)?.toInt() ?? 1,
      total: (meta['total'] as num?)?.toInt() ?? data.length,
    );
  }
}

/// Lê `data` de uma resposta como lista de objetos.
List<T> parseList<T>(Json json, T Function(Json) parse) =>
    (json['data'] as List? ?? const [])
        .map((e) => parse(Map<String, dynamic>.from(e as Map)))
        .toList();

/// Lê `data` de uma resposta como objeto.
Json dataOf(Json json) => json['data'] is Map
    ? Map<String, dynamic>.from(json['data'] as Map)
    : <String, dynamic>{};
