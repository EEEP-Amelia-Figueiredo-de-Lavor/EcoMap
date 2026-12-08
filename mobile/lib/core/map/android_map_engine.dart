import 'dart:async';
import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' as gm;

import '../theme/app_colors.dart';
import 'eco_map_view.dart';
import 'geo.dart';
import 'marker_painter.dart';

/// Android: Maps SDK for Android via `google_maps_flutter`.
class AndroidMapEngine implements MapEngine {
  @override
  Widget build(EcoMapProps props) => _AndroidMap(props: props);
}

class _AndroidMap extends StatefulWidget {
  const _AndroidMap({required this.props});

  final EcoMapProps props;

  @override
  State<_AndroidMap> createState() => _AndroidMapState();
}

class _AndroidMapState extends State<_AndroidMap> implements EcoMapFitDelegate {
  // Oculta comércios do mapa base para destacar os pontos do EcoMap
  // (mesmo estilo da página do Windows).
  static const _style =
      '[{"featureType":"poi.business","stylers":[{"visibility":"off"}]}]';

  final Completer<gm.GoogleMapController> _controller = Completer();
  final Map<String, gm.BitmapDescriptor> _icons = {};
  gm.BitmapDescriptor? _userDot;
  late gm.CameraPosition _position;

  EcoMapProps get props => widget.props;

  @override
  void initState() {
    super.initState();
    _position = gm.CameraPosition(
      target: _latLng(props.initialCenter),
      zoom: props.initialZoom,
    );
    props.controller?.attach(this);
    _loadIcons();
  }

  @override
  void didUpdateWidget(covariant _AndroidMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.props.controller != props.controller) {
      oldWidget.props.controller?.detach(this);
      props.controller?.attach(this);
    }
    _loadIcons();
  }

  @override
  void dispose() {
    props.controller?.detach(this);
    super.dispose();
  }

  Future<void> _loadIcons() async {
    final colors = <Color>{
      for (final m in props.markers) m.muted ? AppColors.markerMuted : m.color,
      if (props.pin != null) props.pinColor ?? AppColors.primary,
    };
    var changed = false;
    for (final color in colors) {
      final key = '${color.toARGB32()}';
      if (_icons.containsKey(key)) continue;
      final bytes = await MarkerPainter.png(color);
      _icons[key] = gm.BitmapDescriptor.bytes(bytes, width: 40, height: 52);
      changed = true;
    }
    if (_userDot == null && props.userLocation != null) {
      _userDot = gm.BitmapDescriptor.bytes(
        await MarkerPainter.userDotPng(),
        width: 22,
        height: 22,
      );
      changed = true;
    }
    if (changed && mounted) setState(() {});
  }

  gm.BitmapDescriptor _icon(Color color) =>
      _icons['${color.toARGB32()}'] ?? gm.BitmapDescriptor.defaultMarker;

  static gm.LatLng _latLng(GeoPoint p) => gm.LatLng(p.lat, p.lng);
  static GeoPoint _geo(gm.LatLng p) => GeoPoint(p.latitude, p.longitude);

  Set<gm.Marker> _markers() {
    final result = <gm.Marker>{
      for (final m in props.markers)
        gm.Marker(
          markerId: gm.MarkerId(m.id),
          position: _latLng(m.position),
          icon: _icon(m.muted ? AppColors.markerMuted : m.color),
          infoWindow: gm.InfoWindow(title: m.title),
          zIndexInt: m.muted ? 1 : 2,
          onTap: () => props.onMarkerTap?.call(m.id),
        ),
    };
    final pin = props.pin;
    if (pin != null) {
      result.add(
        gm.Marker(
          markerId: const gm.MarkerId('__pin'),
          position: _latLng(pin),
          icon: _icon(props.pinColor ?? AppColors.primary),
          draggable: props.pinDraggable,
          zIndexInt: 10,
          onDragEnd: (p) => props.onPinMoved?.call(_geo(p)),
        ),
      );
    }
    final user = props.userLocation;
    if (user != null && _userDot != null) {
      result.add(
        gm.Marker(
          markerId: const gm.MarkerId('__user'),
          position: _latLng(user),
          icon: _userDot!,
          anchor: const Offset(0.5, 0.5),
          consumeTapEvents: true,
          zIndexInt: 5,
        ),
      );
    }
    return result;
  }

  Future<void> _emitIdle() async {
    if (!_controller.isCompleted) return;
    final c = await _controller.future;
    gm.LatLngBounds? region;
    try {
      region = await c.getVisibleRegion();
    } catch (_) {}
    final camera = MapCamera(
      center: _geo(_position.target),
      zoom: _position.zoom,
      bounds: region == null
          ? null
          : GeoBounds(
              south: region.southwest.latitude,
              west: region.southwest.longitude,
              north: region.northeast.latitude,
              east: region.northeast.longitude,
            ),
    );
    props.controller?.updateCamera(camera);
    props.onCameraIdle?.call(camera);
  }

  @override
  Future<void> moveCamera(GeoPoint target, {double? zoom}) async {
    final c = await _controller.future;
    await c.animateCamera(
      zoom == null
          ? gm.CameraUpdate.newLatLng(_latLng(target))
          : gm.CameraUpdate.newLatLngZoom(_latLng(target), zoom),
    );
  }

  @override
  Future<void> fitPoints(
    List<GeoPoint> points, {
    required EdgeInsets padding,
  }) async {
    final c = await _controller.future;
    final lats = points.map((p) => p.lat);
    final lngs = points.map((p) => p.lng);
    // O SDK aceita só uma margem igual nos quatro lados.
    await c.animateCamera(
      gm.CameraUpdate.newLatLngBounds(
        gm.LatLngBounds(
          southwest: gm.LatLng(lats.reduce(min), lngs.reduce(min)),
          northeast: gm.LatLng(lats.reduce(max), lngs.reduce(max)),
        ),
        padding.left,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return gm.GoogleMap(
      initialCameraPosition: _position,
      style: _style,
      markers: _markers(),
      polylines: {
        if (props.route.isNotEmpty)
          gm.Polyline(
            polylineId: const gm.PolylineId('__route'),
            points: [for (final p in props.route) _latLng(p)],
            color: props.routeColor ?? AppColors.primary,
            width: 6,
          ),
      },
      myLocationButtonEnabled: false,
      mapToolbarEnabled: false,
      zoomControlsEnabled: true,
      compassEnabled: false,
      onMapCreated: (c) {
        if (!_controller.isCompleted) _controller.complete(c);
      },
      onCameraMove: (p) => _position = p,
      onCameraIdle: _emitIdle,
      onTap: (p) => props.onMapTap?.call(_geo(p)),
    );
  }
}
