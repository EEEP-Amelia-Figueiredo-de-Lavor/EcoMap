import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/map/geo.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/paginated.dart';
import '../../../core/providers.dart';
import '../domain/models.dart';

/// Endereço vindo da geocodificação (backend + Google).
class GeoAddress {
  const GeoAddress({
    this.formatted,
    this.street,
    this.number,
    this.neighborhood,
    this.city,
    this.state,
    this.postalCode,
    this.position,
  });

  final String? formatted;
  final String? street;
  final String? number;
  final String? neighborhood;
  final String? city;
  final String? state;
  final String? postalCode;
  final GeoPoint? position;

  factory GeoAddress.fromJson(Json json) {
    final lat = json['latitude'];
    final lng = json['longitude'];
    return GeoAddress(
      formatted: json['formatted_address'] as String?,
      street: json['street'] as String?,
      number: json['number'] as String?,
      neighborhood: json['neighborhood'] as String?,
      city: json['city'] as String?,
      state: json['state'] as String?,
      postalCode: json['postal_code'] as String?,
      position: lat is num && lng is num
          ? GeoPoint(lat.toDouble(), lng.toDouble())
          : null,
    );
  }
}

class PlaceSuggestion {
  const PlaceSuggestion({
    required this.placeId,
    required this.description,
    this.mainText,
    this.secondaryText,
  });

  final String placeId;
  final String description;
  final String? mainText;
  final String? secondaryText;

  factory PlaceSuggestion.fromJson(Json json) => PlaceSuggestion(
    placeId: json['place_id'] as String,
    description: json['description'] as String? ?? '',
    mainText: json['main_text'] as String?,
    secondaryText: json['secondary_text'] as String?,
  );
}

class LegalText {
  const LegalText({
    required this.title,
    required this.version,
    required this.body,
  });

  final String title;
  final String version;
  final String body;
}

class MapRepository {
  MapRepository(this._api);

  final ApiClient _api;

  Future<List<WasteCategory>> wasteCategories() async =>
      parseList(await _api.get('waste-categories'), WasteCategory.fromJson);

  /// Pontos ativos na área visível do mapa, filtrados pela categoria.
  Future<List<CollectionPoint>> pointsInArea({
    required GeoBounds bounds,
    String? categorySlug,
  }) async => parseList(
    await _api.get(
      'collection-points',
      query: {'bbox': bounds.toQuery(), 'category': categorySlug},
    ),
    CollectionPoint.fromJson,
  );

  Future<CollectionPoint> point(String uuid) async => CollectionPoint.fromJson(
    dataOf(await _api.get('collection-points/$uuid')),
  );

  Future<GeoAddress> reverseGeocode(GeoPoint p) async => GeoAddress.fromJson(
    dataOf(
      await _api.get('geocoding/reverse', query: {'lat': p.lat, 'lng': p.lng}),
    ),
  );

  Future<List<PlaceSuggestion>> autocomplete(
    String query, {
    String? session,
    GeoPoint? near,
  }) async => parseList(
    await _api.get(
      'places/autocomplete',
      query: {
        'q': query,
        'session': session,
        'lat': near?.lat,
        'lng': near?.lng,
      },
    ),
    PlaceSuggestion.fromJson,
  );

  Future<GeoAddress> place(String placeId, {String? session}) async =>
      GeoAddress.fromJson(
        dataOf(
          await _api.get(
            'places/${Uri.encodeComponent(placeId)}',
            query: {'session': session},
          ),
        ),
      );

  Future<LegalText> legal(String document) async {
    final data = dataOf(await _api.get('legal/$document'));
    return LegalText(
      title: data['title'] as String? ?? '',
      version: data['version'] as String? ?? '',
      body: data['body'] as String? ?? '',
    );
  }
}

final mapRepositoryProvider = Provider<MapRepository>(
  (ref) => MapRepository(ref.watch(apiClientProvider)),
);

/// Categorias ativas, em ordem de exibição.
final wasteCategoriesProvider = FutureProvider<List<WasteCategory>>(
  (ref) => ref.watch(mapRepositoryProvider).wasteCategories(),
);

final pointDetailProvider = FutureProvider.autoDispose
    .family<CollectionPoint, String>(
      (ref, uuid) => ref.watch(mapRepositoryProvider).point(uuid),
    );

final legalProvider = FutureProvider.autoDispose.family<LegalText, String>(
  (ref, doc) => ref.watch(mapRepositoryProvider).legal(doc),
);
