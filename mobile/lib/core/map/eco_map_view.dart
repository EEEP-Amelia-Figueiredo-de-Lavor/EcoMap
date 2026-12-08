import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_config.dart';
import 'android_map_engine.dart';
import 'geo.dart';
import 'osm_map_engine.dart';
import 'windows_map_engine.dart';

/// Propriedades comuns aos mapas de todas as plataformas.
class EcoMapProps {
  const EcoMapProps({
    required this.initialCenter,
    this.initialZoom = 15,
    this.markers = const [],
    this.pin,
    this.pinDraggable = false,
    this.pinColor,
    this.userLocation,
    this.controller,
    this.onCameraIdle,
    this.onMarkerTap,
    this.onMapTap,
    this.onPinMoved,
    this.route = const [],
    this.routeColor,
  });

  final GeoPoint initialCenter;
  final double initialZoom;
  final List<MapMarker> markers;
  final GeoPoint? pin;
  final bool pinDraggable;
  final Color? pinColor;
  final GeoPoint? userLocation;
  final EcoMapController? controller;
  final ValueChanged<MapCamera>? onCameraIdle;
  final ValueChanged<String>? onMarkerTap;
  final ValueChanged<GeoPoint>? onMapTap;
  final ValueChanged<GeoPoint>? onPinMoved;

  /// Caminho até o ponto (linha desenhada sobre o mapa).
  final List<GeoPoint> route;
  final Color? routeColor;
}

/// Comandos imperativos (mover a câmera). Cada implementação se registra
/// como delegado ao montar o mapa.
class EcoMapController {
  EcoMapDelegate? _delegate;
  MapCamera? _last;

  /// Última posição conhecida da câmera.
  MapCamera? get camera => _last;

  void attach(EcoMapDelegate delegate) => _delegate = delegate;
  void detach(EcoMapDelegate delegate) {
    if (identical(_delegate, delegate)) _delegate = null;
  }

  void updateCamera(MapCamera camera) => _last = camera;

  Future<void> moveCamera(GeoPoint target, {double? zoom}) async =>
      _delegate?.moveCamera(target, zoom: zoom);

  /// Enquadra todos os [points] (ex.: a rota inteira). Mapas que não sabem
  /// enquadrar ignoram.
  Future<void> fitPoints(List<GeoPoint> points, {EdgeInsets? padding}) async {
    final d = _delegate;
    if (d is EcoMapFitDelegate && points.isNotEmpty) {
      await d.fitPoints(points, padding: padding ?? const EdgeInsets.all(48));
    }
  }
}

abstract class EcoMapDelegate {
  Future<void> moveCamera(GeoPoint target, {double? zoom});
}

/// Mapas que conseguem enquadrar vários pontos de uma vez.
abstract class EcoMapFitDelegate implements EcoMapDelegate {
  Future<void> fitPoints(List<GeoPoint> points, {required EdgeInsets padding});
}

/// Fábrica do mapa por plataforma. Os testes trocam por um mapa falso.
abstract class MapEngine {
  Widget build(EcoMapProps props);
}

/// Google Maps quando o build liga `GOOGLE_MAPS`; senão, `flutter_map` +
/// OpenStreetMap em todas as plataformas (sem chave).
MapEngine _defaultEngine() {
  if (AppConfig.useGoogleMaps && !kIsWeb) {
    if (defaultTargetPlatform == TargetPlatform.android) {
      return AndroidMapEngine();
    }
    if (defaultTargetPlatform == TargetPlatform.windows) {
      return WindowsMapEngine();
    }
  }
  return OsmMapEngine();
}

final mapEngineProvider = Provider<MapEngine>((ref) => _defaultEngine());

/// Mapa do EcoMap. As telas usam só este widget, sem saber a plataforma.
class EcoMapView extends ConsumerWidget {
  const EcoMapView(this.props, {super.key});

  final EcoMapProps props;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      ref.watch(mapEngineProvider).build(props);
}
