import 'dart:math' as math;

import 'package:flutter/widgets.dart';

@immutable
class GeoPoint {
  const GeoPoint(this.lat, this.lng);

  final double lat;
  final double lng;

  @override
  bool operator ==(Object other) =>
      other is GeoPoint && other.lat == lat && other.lng == lng;

  @override
  int get hashCode => Object.hash(lat, lng);

  @override
  String toString() => 'GeoPoint($lat, $lng)';

  /// Distância aproximada em metros (haversine).
  double distanceTo(GeoPoint other) {
    const r = 6371000.0;
    final dLat = _rad(other.lat - lat);
    final dLng = _rad(other.lng - lng);
    final a =
        math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_rad(lat)) *
            math.cos(_rad(other.lat)) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    return 2 * r * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  }

  static double _rad(double deg) => deg * math.pi / 180;
}

/// Área visível do mapa (sul, oeste, norte, leste).
@immutable
class GeoBounds {
  const GeoBounds({
    required this.south,
    required this.west,
    required this.north,
    required this.east,
  });

  final double south;
  final double west;
  final double north;
  final double east;

  double get latSpan => north - south;
  double get lngSpan => east - west;

  /// Formato do parâmetro `bbox` da API: `south,west,north,east`.
  String toQuery() =>
      [south, west, north, east].map((v) => v.toStringAsFixed(6)).join(',');

  /// Limita a área ao máximo aceito pela API (1,5° por lado), mantendo o centro.
  GeoBounds clampSpan(double maxSpan) {
    if (latSpan <= maxSpan && lngSpan <= maxSpan) return this;
    final cLat = (north + south) / 2;
    final cLng = (east + west) / 2;
    final hLat = math.min(latSpan, maxSpan) / 2;
    final hLng = math.min(lngSpan, maxSpan) / 2;
    return GeoBounds(
      south: cLat - hLat,
      west: cLng - hLng,
      north: cLat + hLat,
      east: cLng + hLng,
    );
  }

  /// Amplia a área em [factor] vezes (pílula "Ampliar busca").
  GeoBounds expand(double factor) {
    final cLat = (north + south) / 2;
    final cLng = (east + west) / 2;
    final hLat = latSpan * factor / 2;
    final hLng = lngSpan * factor / 2;
    return GeoBounds(
      south: math.max(-90, cLat - hLat),
      west: math.max(-180, cLng - hLng),
      north: math.min(90, cLat + hLat),
      east: math.min(180, cLng + hLng),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is GeoBounds &&
      other.south == south &&
      other.west == west &&
      other.north == north &&
      other.east == east;

  @override
  int get hashCode => Object.hash(south, west, north, east);
}

@immutable
class MapCamera {
  const MapCamera({required this.center, required this.zoom, this.bounds});

  final GeoPoint center;
  final double zoom;
  final GeoBounds? bounds;
}

/// Marcador do mapa: pino na [color] com centro `markerCenter`.
@immutable
class MapMarker {
  const MapMarker({
    required this.id,
    required this.position,
    required this.color,
    this.title = '',
    this.muted = false,
  });

  final String id;
  final GeoPoint position;
  final Color color;
  final String title;

  /// Pontos existentes em cinza (revisão de aprovação).
  final bool muted;

  @override
  bool operator ==(Object other) =>
      other is MapMarker &&
      other.id == id &&
      other.position == position &&
      other.color == color &&
      other.title == title &&
      other.muted == muted;

  @override
  int get hashCode => Object.hash(id, position, color, title, muted);
}
