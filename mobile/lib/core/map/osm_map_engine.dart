import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart' as fm;
import 'package:latlong2/latlong.dart' as ll;

import '../config/app_config.dart';
import '../theme/app_colors.dart';
import 'eco_map_view.dart';
import 'geo.dart';
import 'marker_painter.dart';

/// Mapa em Flutter puro (`flutter_map`) com blocos do OpenStreetMap ou de
/// outro provedor no mesmo formato (`MAP_TILE_URL`). Igual no Android e no
/// Windows e não precisa de chave do Google.
class OsmMapEngine implements MapEngine {
  OsmMapEngine({this.tileProvider});

  /// Origem dos blocos; o padrão baixa da rede. Os testes podem trocar.
  final fm.TileProvider? tileProvider;

  @override
  Widget build(EcoMapProps props) =>
      _OsmMap(props: props, tileProvider: tileProvider);
}

class _OsmMap extends StatefulWidget {
  const _OsmMap({required this.props, this.tileProvider});

  final EcoMapProps props;
  final fm.TileProvider? tileProvider;

  @override
  State<_OsmMap> createState() => _OsmMapState();
}

class _OsmMapState extends State<_OsmMap> implements EcoMapFitDelegate {
  static const _pinWidth = 40.0;
  static const _pinHeight = 52.0;

  final _controller = fm.MapController();
  final _mapKey = GlobalKey();
  Timer? _idle;
  bool _ready = false;

  /// Posição do pino enquanto o usuário o arrasta.
  GeoPoint? _draggingPin;

  EcoMapProps get props => widget.props;

  @override
  void initState() {
    super.initState();
    props.controller?.attach(this);
  }

  @override
  void didUpdateWidget(covariant _OsmMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.props.controller != props.controller) {
      oldWidget.props.controller?.detach(this);
      props.controller?.attach(this);
    }
  }

  @override
  void dispose() {
    _idle?.cancel();
    props.controller?.detach(this);
    _controller.dispose();
    super.dispose();
  }

  static ll.LatLng _ll(GeoPoint p) => ll.LatLng(p.lat, p.lng);
  static GeoPoint _geo(ll.LatLng p) => GeoPoint(p.latitude, p.longitude);

  /// Equivalente ao "câmera parada" do Google Maps: avisa 250 ms depois do
  /// último movimento.
  void _scheduleIdle() {
    _idle?.cancel();
    _idle = Timer(const Duration(milliseconds: 250), _emitIdle);
  }

  void _emitIdle() {
    if (!mounted || !_ready) return;
    final c = _controller.camera;
    final b = c.visibleBounds;
    final camera = MapCamera(
      center: _geo(c.center),
      zoom: c.zoom,
      bounds: GeoBounds(
        south: b.south,
        west: b.west,
        north: b.north,
        east: b.east,
      ),
    );
    props.controller?.updateCamera(camera);
    props.onCameraIdle?.call(camera);
  }

  @override
  Future<void> moveCamera(GeoPoint target, {double? zoom}) async {
    if (!_ready) return;
    _controller.move(_ll(target), zoom ?? _controller.camera.zoom);
    _scheduleIdle();
  }

  @override
  Future<void> fitPoints(
    List<GeoPoint> points, {
    required EdgeInsets padding,
  }) async {
    if (!_ready || points.isEmpty) return;
    if (points.length == 1) return moveCamera(points.first, zoom: 16);
    _controller.fitCamera(
      fm.CameraFit.coordinates(
        coordinates: [for (final p in points) _ll(p)],
        padding: padding,
        maxZoom: 17,
      ),
    );
    _scheduleIdle();
  }

  GeoPoint? _pointAt(Offset global) {
    final box = _mapKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return null;
    final local = box.globalToLocal(global);
    return _geo(_controller.camera.screenOffsetToLatLng(local));
  }

  fm.Marker _pinMarker(Color color, GeoPoint at, {String? semantics}) {
    final pin = MapPinIcon(color: color, width: _pinWidth);
    return fm.Marker(
      point: _ll(at),
      width: _pinWidth,
      height: _pinHeight,
      alignment: Alignment.topCenter,
      child: semantics == null ? pin : Semantics(label: semantics, child: pin),
    );
  }

  List<fm.Marker> _markers() {
    final result = <fm.Marker>[];
    final sorted = [...props.markers]
      ..sort((a, b) => (a.muted ? 0 : 1).compareTo(b.muted ? 0 : 1));
    for (final m in sorted) {
      final color = m.muted ? AppColors.markerMuted : m.color;
      result.add(
        fm.Marker(
          point: _ll(m.position),
          width: _pinWidth,
          height: _pinHeight,
          alignment: Alignment.topCenter,
          child: Semantics(
            button: true,
            label: m.title,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => props.onMarkerTap?.call(m.id),
              child: Tooltip(
                message: m.title,
                child: MapPinIcon(color: color, width: _pinWidth),
              ),
            ),
          ),
        ),
      );
    }
    final user = props.userLocation;
    if (user != null) {
      result.add(
        fm.Marker(
          point: _ll(user),
          width: 22,
          height: 22,
          child: Semantics(label: 'Sua localização', child: const _UserDot()),
        ),
      );
    }
    final pin = _draggingPin ?? props.pin;
    if (pin != null) {
      final color = props.pinColor ?? AppColors.primary;
      if (!props.pinDraggable) {
        result.add(_pinMarker(color, pin, semantics: 'Local do ponto'));
      } else {
        result.add(
          fm.Marker(
            point: _ll(pin),
            width: _pinWidth,
            height: _pinHeight,
            alignment: Alignment.topCenter,
            child: Semantics(
              label: 'Local do ponto. Arraste para ajustar.',
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onPanStart: (_) => setState(() => _draggingPin = pin),
                onPanUpdate: (d) {
                  // O pino aponta pela ponta de baixo.
                  final p = _pointAt(
                    d.globalPosition + const Offset(0, _pinHeight / 2),
                  );
                  if (p != null) setState(() => _draggingPin = p);
                },
                onPanEnd: (_) {
                  final p = _draggingPin;
                  setState(() => _draggingPin = null);
                  if (p != null) props.onPinMoved?.call(p);
                },
                child: MapPinIcon(color: color, width: _pinWidth),
              ),
            ),
          ),
        );
      }
    }
    return result;
  }

  /// Tema escuro: inverte os blocos e devolve as cores originais (água azul,
  /// parques verdes) para o mapa não ofuscar.
  static const _darkTiles = ColorFilter.matrix([
    0.4879, -1.2155, -0.1224, 0, 246.75, //
    -0.3621, -0.3655, -0.1224, 0, 246.75, //
    -0.3621, -1.2155, 0.7276, 0, 246.75, //
    0, 0, 0, 1, 0, //
  ]);

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return fm.FlutterMap(
      key: _mapKey,
      mapController: _controller,
      options: fm.MapOptions(
        initialCenter: _ll(props.initialCenter),
        initialZoom: props.initialZoom,
        minZoom: 3,
        maxZoom: 19,
        backgroundColor: const Color(0xFFEDEFE8),
        interactionOptions: fm.InteractionOptions(
          flags: _draggingPin == null
              ? fm.InteractiveFlag.all & ~fm.InteractiveFlag.rotate
              : fm.InteractiveFlag.none,
        ),
        onMapReady: () {
          _ready = true;
          _scheduleIdle();
        },
        onPositionChanged: (_, _) => _scheduleIdle(),
        onTap: (_, p) => props.onMapTap?.call(_geo(p)),
      ),
      children: [
        fm.TileLayer(
          urlTemplate: AppConfig.mapTileUrl,
          userAgentPackageName: 'br.com.ecomap.ecomap',
          maxNativeZoom: 19,
          tileProvider: widget.tileProvider,
          tileBuilder: dark
              ? (context, tile, _) =>
                    ColorFiltered(colorFilter: _darkTiles, child: tile)
              : null,
        ),
        if (props.route.length > 1)
          fm.PolylineLayer(
            polylines: [
              fm.Polyline(
                points: [for (final p in props.route) _ll(p)],
                strokeWidth: 6,
                color: props.routeColor ?? const Color(0xFF0E7A43),
                borderStrokeWidth: 2,
                borderColor: dark
                    ? const Color(0xFF12181A)
                    : const Color(0xFFFFFFFF),
              ),
            ],
          ),
        fm.MarkerLayer(markers: _markers()),
        // Crédito obrigatório do OpenStreetMap, afastado dos cantos
        // arredondados da moldura.
        Padding(
          padding: const EdgeInsets.only(right: 24, bottom: 6),
          child: DefaultTextStyle.merge(
            style: TextStyle(
              color: dark ? const Color(0xFFEDEAE1) : const Color(0xFF1A1A1A),
              fontSize: 11,
            ),
            child: fm.SimpleAttributionWidget(
              source: const Text('OpenStreetMap'),
              backgroundColor: dark
                  ? const Color(0xCC12181A)
                  : const Color(0xCCFFFFFF),
            ),
          ),
        ),
      ],
    );
  }
}

class _UserDot extends StatelessWidget {
  const _UserDot();

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: const Color(0xFF0596FF),
      shape: BoxShape.circle,
      border: Border.all(color: AppColors.card, width: 3),
    ),
  );
}
