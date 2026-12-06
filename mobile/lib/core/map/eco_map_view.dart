import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'geo.dart';
import 'osm_map_engine.dart';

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
}

abstract class EcoMapDelegate {
  Future<void> moveCamera(GeoPoint target, {double? zoom});
}

/// Fábrica do mapa por plataforma. Os testes trocam por um mapa falso.
abstract class MapEngine {
  Widget build(EcoMapProps props);
}

/// Padrão: `flutter_map` + OpenStreetMap em todas as plataformas (sem chave
/// do Google). Os motores antigos (Google Maps no Android, WebView no Windows)
/// continuam em `android_map_engine.dart` e `windows_map_engine.dart`.
MapEngine _defaultEngine() => OsmMapEngine();

final mapEngineProvider = Provider<MapEngine>((ref) => _defaultEngine());

/// Mapa do EcoMap. As telas usam só este widget, sem saber a plataforma.
class EcoMapView extends ConsumerWidget {
  const EcoMapView(this.props, {super.key});

  final EcoMapProps props;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      ref.watch(mapEngineProvider).build(props);
}
