import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:webview_windows/webview_windows.dart';

import '../config/app_config.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import 'eco_map_view.dart';
import 'geo.dart';

/// Windows: Maps JavaScript API dentro do WebView2, carregando a página
/// `/map-embed` do backend. App e página trocam mensagens JSON.
class WindowsMapEngine implements MapEngine {
  @override
  Widget build(EcoMapProps props) => _WindowsMap(props: props);
}

class _WindowsMap extends StatefulWidget {
  const _WindowsMap({required this.props});

  final EcoMapProps props;

  @override
  State<_WindowsMap> createState() => _WindowsMapState();
}

class _WindowsMapState extends State<_WindowsMap> implements EcoMapFitDelegate {
  final _controller = WebviewController();
  final _subscriptions = <StreamSubscription<dynamic>>[];
  final Uri _embed = AppConfig.mapEmbedUri;

  bool _initialized = false;
  bool _pageReady = false;
  String? _currentUrl;
  String? _failure;

  EcoMapProps get props => widget.props;

  @override
  void initState() {
    super.initState();
    props.controller?.attach(this);
    _start();
  }

  Future<void> _start() async {
    try {
      final version = await WebviewController.getWebViewVersion();
      if (version == null) {
        _fail(
          'Para ver o mapa no Windows, instale o Microsoft Edge WebView2 Runtime.',
        );
        return;
      }
      await _controller.initialize();
      await _controller.setPopupWindowPolicy(WebviewPopupWindowPolicy.deny);
      await _controller.setBackgroundColor(AppColors.background);
      _subscriptions
        ..add(_controller.url.listen((url) => _currentUrl = url))
        ..add(_controller.webMessage.listen(_onMessage))
        ..add(
          _controller.onLoadError.listen((_) {
            _fail('Sem conexão com o mapa. Confira sua rede e tente de novo.');
          }),
        );
      await _controller.loadUrl(_embed.toString());
      if (!mounted) return;
      setState(() => _initialized = true);
    } catch (e) {
      debugPrint('Falha ao iniciar o WebView2: $e');
      _fail('O mapa não pôde ser aberto neste computador.');
    }
  }

  void _fail(String message) {
    if (!mounted) return;
    setState(() => _failure = message);
  }

  /// Só aceita mensagens da página de mapa do próprio backend.
  bool get _trustedOrigin {
    final url = _currentUrl;
    if (url == null) return false;
    final current = Uri.tryParse(url);
    return current != null &&
        current.scheme == _embed.scheme &&
        current.host == _embed.host &&
        current.port == _embed.port &&
        current.path == _embed.path;
  }

  void _onMessage(dynamic raw) {
    if (!_trustedOrigin) return;
    final msg = raw is Map ? raw : (raw is String ? _decode(raw) : null);
    if (msg == null) return;
    switch (msg['type']) {
      case 'ready':
        _pageReady = true;
        _post({
          'type': 'init',
          'lat': props.initialCenter.lat,
          'lng': props.initialCenter.lng,
          'zoom': props.initialZoom,
        });
        _syncAll();
      case 'cameraIdle':
        final center = msg['center'];
        final bounds = msg['bounds'];
        if (center is! Map) return;
        final camera = MapCamera(
          center: GeoPoint(_num(center['lat']), _num(center['lng'])),
          zoom: _num(msg['zoom']),
          bounds: bounds is Map
              ? GeoBounds(
                  south: _num(bounds['south']),
                  west: _num(bounds['west']),
                  north: _num(bounds['north']),
                  east: _num(bounds['east']),
                )
              : null,
        );
        props.controller?.updateCamera(camera);
        props.onCameraIdle?.call(camera);
      case 'markerTap':
        final id = msg['id'];
        if (id is String) props.onMarkerTap?.call(id);
      case 'mapTap':
        props.onMapTap?.call(GeoPoint(_num(msg['lat']), _num(msg['lng'])));
      case 'pinMoved':
        props.onPinMoved?.call(GeoPoint(_num(msg['lat']), _num(msg['lng'])));
      case 'error':
        // A própria página mostra a mensagem (chave ausente, falha de rede).
        debugPrint('Mapa (Windows): ${msg['message']}');
    }
  }

  static Map<dynamic, dynamic>? _decode(String raw) {
    try {
      final value = jsonDecode(raw);
      return value is Map ? value : null;
    } catch (_) {
      return null;
    }
  }

  static double _num(dynamic v) => v is num ? v.toDouble() : 0;

  Future<void> _post(Map<String, dynamic> message) async {
    if (!_initialized && !_pageReady) return;
    try {
      await _controller.postWebMessage(jsonEncode(message));
    } catch (e) {
      debugPrint('Falha ao enviar mensagem ao mapa: $e');
    }
  }

  void _syncAll() {
    _syncMarkers();
    _syncPin();
    _syncUser();
    _syncRoute();
  }

  void _syncRoute() {
    if (!_pageReady) return;
    _post({
      'type': 'setRoute',
      'points': [
        for (final p in props.route) {'lat': p.lat, 'lng': p.lng},
      ],
      'color': _hex(props.routeColor ?? AppColors.primary),
    });
  }

  static String _hex(Color c) => AppColors.toHex(c);

  void _syncMarkers() {
    if (!_pageReady) return;
    _post({
      'type': 'setMarkers',
      'markers': [
        for (final m in props.markers)
          {
            'id': m.id,
            'lat': m.position.lat,
            'lng': m.position.lng,
            'color': _hex(m.color),
            'title': m.title,
            'muted': m.muted,
          },
      ],
    });
  }

  void _syncPin() {
    if (!_pageReady) return;
    final pin = props.pin;
    if (pin == null) {
      _post({'type': 'clearPin'});
    } else {
      _post({
        'type': 'setPin',
        'lat': pin.lat,
        'lng': pin.lng,
        'draggable': props.pinDraggable,
        'color': _hex(props.pinColor ?? AppColors.primary),
      });
    }
  }

  void _syncUser() {
    final user = props.userLocation;
    if (!_pageReady || user == null) return;
    _post({'type': 'setUserLocation', 'lat': user.lat, 'lng': user.lng});
  }

  @override
  void didUpdateWidget(covariant _WindowsMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    final old = oldWidget.props;
    if (old.controller != props.controller) {
      old.controller?.detach(this);
      props.controller?.attach(this);
    }
    if (!listEquals(old.markers, props.markers)) _syncMarkers();
    if (old.pin != props.pin ||
        old.pinDraggable != props.pinDraggable ||
        old.pinColor != props.pinColor) {
      _syncPin();
    }
    if (old.userLocation != props.userLocation) _syncUser();
    if (!listEquals(old.route, props.route)) _syncRoute();
  }

  @override
  Future<void> moveCamera(GeoPoint target, {double? zoom}) => _post({
    'type': 'moveCamera',
    'lat': target.lat,
    'lng': target.lng,
    'zoom': ?zoom,
  });

  @override
  Future<void> fitPoints(
    List<GeoPoint> points, {
    required EdgeInsets padding,
  }) => _post({
    'type': 'fitPoints',
    'points': [
      for (final p in points) {'lat': p.lat, 'lng': p.lng},
    ],
    'padding': {
      'top': padding.top,
      'right': padding.right,
      'bottom': padding.bottom,
      'left': padding.left,
    },
  });

  @override
  void dispose() {
    props.controller?.detach(this);
    for (final s in _subscriptions) {
      s.cancel();
    }
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final failure = _failure;
    if (failure != null) {
      return ColoredBox(
        color: AppColors.background,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              failure,
              textAlign: TextAlign.center,
              style: AppText.bodyText,
            ),
          ),
        ),
      );
    }
    if (!_initialized) {
      return const ColoredBox(color: AppColors.background);
    }
    return Webview(_controller);
  }
}
