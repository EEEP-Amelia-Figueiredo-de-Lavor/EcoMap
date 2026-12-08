import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/material.dart';

import '../../../core/config/app_config.dart';
import '../../../core/theme/eco_icons.dart';

import '../../../app/routes.dart';
import '../../../core/map/eco_map_view.dart';
import '../../../core/map/geo.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/map/routing.dart';
import '../../../core/theme/palette.dart';
import '../../../core/widgets/b_shell.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/widgets/category_circle.dart';
import '../../../core/utils/links.dart';
import '../../../core/widgets/pill_button.dart';
import '../../../core/widgets/states.dart';
import '../data/map_repository.dart';
import '../domain/models.dart';
import 'category_guide_sheet.dart';
import 'location_controller.dart';
import 'point_details_panel.dart';

/// Argumentos opcionais da rota de pontos.
class PointsRouteArgs {
  const PointsRouteArgs({this.category, this.focusPoint, this.center});

  final WasteCategory? category;
  final String? focusPoint;
  final GeoPoint? center;
}

/// Telas 04 e 05: mapa com os pontos da categoria e painel de detalhes.
class PointsMapScreen extends ConsumerStatefulWidget {
  const PointsMapScreen({
    super.key,
    required this.slug,
    this.category,
    this.focusPoint,
    this.center,
  });

  final String slug;
  final WasteCategory? category;

  /// Abre já com este ponto selecionado (ex.: "Minhas sugestões").
  final String? focusPoint;

  /// Centro inicial (o ponto em foco); sem ele, a localização do usuário.
  final GeoPoint? center;

  @override
  ConsumerState<PointsMapScreen> createState() => _PointsMapScreenState();
}

class _PointsMapScreenState extends ConsumerState<PointsMapScreen> {
  /// Limite da API para a área consultada (graus por lado).
  static const _maxSpan = 1.5;

  final _map = EcoMapController();
  Timer? _debounce;
  GeoBounds? _lastBounds;
  List<CollectionPoint> _points = const [];
  bool _loading = false;
  bool _clamped = false;
  Object? _error;
  String? _selected;
  int _request = 0;

  /// Rota até um ponto (null = sem rota).
  CollectionPoint? _routeTo;
  RouteResult? _route;
  TravelMode _mode = TravelMode.foot;
  bool _routing = false;
  String? _routeError;
  int _routeRequest = 0;

  @override
  void initState() {
    super.initState();
    _selected = widget.focusPoint;
    Future.microtask(() => ref.read(mapLocationProvider.notifier).ensure());
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  WasteCategory? _category(List<WasteCategory>? all) {
    if (widget.category != null) return widget.category;
    if (all == null) return null;
    for (final c in all) {
      if (c.slug == widget.slug) return c;
    }
    return null;
  }

  void _onCameraIdle(MapCamera camera) {
    final bounds = camera.bounds;
    if (bounds == null) return;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () => _load(bounds));
  }

  Future<void> _load(GeoBounds bounds) async {
    final id = ++_request;
    final clamped = bounds.clampSpan(_maxSpan);
    setState(() {
      _loading = true;
      _error = null;
      _lastBounds = bounds;
      _clamped = clamped != bounds;
    });
    try {
      final points = await ref
          .read(mapRepositoryProvider)
          .pointsInArea(bounds: clamped, categorySlug: widget.slug);
      if (!mounted || id != _request) return;
      setState(() => _points = points);
    } on ApiException catch (e) {
      if (mounted && id == _request) setState(() => _error = e);
    } finally {
      if (mounted && id == _request) setState(() => _loading = false);
    }
  }

  void _expand() {
    final camera = _map.camera;
    if (camera == null) return;
    _map.moveCamera(camera.center, zoom: (camera.zoom - 2).clamp(3, 20));
  }

  void _suggest() => context.push(Routes.suggest);

  void _startRoute(CollectionPoint point) {
    setState(() {
      _routeTo = point;
      _selected = null;
    });
    _calcRoute();
  }

  void _closeRoute() {
    final back = _routeTo?.uuid;
    final c = _routeTo?.position;
    _routeRequest++;
    setState(() {
      _routeTo = null;
      _route = null;
      _routeError = null;
      _routing = false;
      _selected = back;
    });
    if (c != null) _map.moveCamera(c);
  }

  void _setMode(TravelMode mode) {
    if (mode == _mode) return;
    setState(() => _mode = mode);
    _calcRoute();
  }

  Future<void> _calcRoute() async {
    final to = _routeTo;
    if (to == null) return;
    final location = ref.read(mapLocationProvider);
    final from = location.device ?? location.manual;
    final id = ++_routeRequest;
    if (from == null) {
      setState(() {
        _route = null;
        _routing = false;
        _routeError =
            'Precisamos da sua localização para traçar o caminho até o ponto.';
      });
      return;
    }
    setState(() {
      _routing = true;
      _routeError = null;
    });
    try {
      final route = await ref
          .read(routingServiceProvider)
          .route(from, to.position, _mode);
      if (!mounted || id != _routeRequest) return;
      setState(() => _route = route);
      final wide = MediaQuery.sizeOf(context).width >= BShell.wideBreakpoint;
      _map.fitPoints(
        route.path,
        padding: wide
            ? const EdgeInsets.fromLTRB(60, 100, 60, 60)
            : const EdgeInsets.fromLTRB(40, 110, 40, 280),
      );
    } on RoutingException catch (e) {
      if (mounted && id == _routeRequest) {
        setState(() {
          _route = null;
          _routeError = e.message;
        });
      }
    } finally {
      if (mounted && id == _routeRequest) setState(() => _routing = false);
    }
  }

  Future<void> _allowLocation() async {
    await ref.read(mapLocationProvider.notifier).allow();
    if (mounted) _calcRoute();
  }

  void _leave() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(Routes.home);
    }
  }

  @override
  Widget build(BuildContext context) {
    final categories = ref.watch(wasteCategoriesProvider).value;
    final category = _category(categories);
    final location = ref.watch(mapLocationProvider);
    final color = category?.color ?? context.eco.primary;
    final name = category?.name ?? '';
    final wide = MediaQuery.sizeOf(context).width >= BShell.wideBreakpoint;

    Widget? side;
    if (_routeTo != null) {
      side = _RouteCard(
        point: _routeTo!,
        route: _route,
        mode: _mode,
        loading: _routing,
        error: _routeError,
        needsLocation: location.device == null && location.manual == null,
        onMode: _setMode,
        onClose: _closeRoute,
        onRetry: _calcRoute,
        onAllowLocation: _allowLocation,
        onExternal: () => openDirections(context, _routeTo!.position),
      );
    } else if (_selected != null) {
      side = PointDetailsPanel(
        uuid: _selected!,
        onClose: () => setState(() => _selected = null),
        onRoute: _startRoute,
      );
    }

    final map = _mapArea(
      location,
      color,
      name,
      category,
      sheetOpen: side != null && !wide,
    );

    return PopScope(
      canPop: _selected == null && _routeTo == null,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_routeTo != null) {
          _closeRoute();
        } else if (_selected != null) {
          setState(() => _selected = null);
        }
      },
      child: Scaffold(
        backgroundColor: context.eco.bg,
        body: wide
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: map),
                  if (side != null)
                    Container(
                      width: 420,
                      decoration: BoxDecoration(
                        border: Border(
                          left: BorderSide(color: context.eco.line),
                        ),
                      ),
                      child: SafeArea(left: false, child: side),
                    ),
                ],
              )
            : Column(
                children: [
                  Expanded(flex: side == null ? 1 : 11, child: map),
                  if (side != null)
                    Expanded(
                      flex: _routeTo != null ? 6 : 9,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          border: Border(
                            top: BorderSide(color: context.eco.line),
                          ),
                        ),
                        child: SafeArea(top: false, child: side),
                      ),
                    ),
                ],
              ),
      ),
    );
  }

  Widget _mapArea(
    MapLocationState location,
    Color color,
    String name,
    WasteCategory? category, {
    required bool sheetOpen,
  }) {
    final p = context.eco;
    final center = widget.center ?? location.center;
    final top = _TopBar(category: category, name: name, onBack: _leave);

    if (center == null) {
      return ColoredBox(
        color: p.surface,
        child: SafeArea(
          child: Column(
            children: [
              Padding(padding: const EdgeInsets.all(12), child: top),
              Expanded(
                child: location.loading || location.status == null
                    ? const LoadingMessage(text: 'Buscando sua localização…')
                    : SingleChildScrollView(
                        child: StateMessage(
                          icon: PhosphorIconsRegular.mapPinSimpleArea,
                          message: 'Sem acesso à sua localização, não dá para mostrar os pontos perto de você.',
                          actionLabel: 'Permitir localização',
                          onAction: () =>
                              ref.read(mapLocationProvider.notifier).allow(),
                        ),
                      ),
              ),
            ],
          ),
        ),
      );
    }

    final routeTo = _routeTo;
    final markers = [
      for (final pt in _points)
        if (routeTo == null || pt.uuid == routeTo.uuid)
          MapMarker(
            id: pt.uuid,
            position: pt.position,
            color: color,
            title: pt.name,
          ),
      if (routeTo != null && !_points.any((pt) => pt.uuid == routeTo.uuid))
        MapMarker(
          id: routeTo.uuid,
          position: routeTo.position,
          color: color,
          title: routeTo.name,
        ),
    ];

    Widget? banner;
    if (routeTo != null) {
      banner = null;
    } else if (_loading) {
      banner = const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2.5),
          ),
          SizedBox(width: 10),
          Flexible(
            child: Text('Buscando pontos perto de você…', style: AppText.small),
          ),
        ],
      );
    } else if (_error != null) {
      banner = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            friendlyError(_error!),
            style: AppText.small,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          PillButton(
            label: 'Tentar de novo',
            compact: true,
            variant: PillVariant.outline,
            onPressed: _lastBounds == null ? null : () => _load(_lastBounds!),
          ),
        ],
      );
    } else if (_lastBounds != null && _points.isEmpty) {
      banner = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Nenhum ponto de $name nesta área.',
            style: AppText.small,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              PillButton(
                label: 'Ampliar busca',
                compact: true,
                variant: PillVariant.outline,
                onPressed: _expand,
              ),
              PillButton(
                label: 'Cadastrar um ponto',
                compact: true,
                variant: PillVariant.secondary,
                icon: PhosphorIconsRegular.mapPinPlus,
                onPressed: _suggest,
              ),
            ],
          ),
        ],
      );
    } else if (_clamped) {
      banner = const Text(
        'Aproxime o mapa para ver todos os pontos da área.',
        style: AppText.small,
        textAlign: TextAlign.center,
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        EcoMapView(
          EcoMapProps(
            initialCenter: center,
            initialZoom: widget.center == null ? 14 : 16,
            markers: markers,
            userLocation: location.device,
            controller: _map,
            onCameraIdle: _onCameraIdle,
            route: _route?.path ?? const [],
            routeColor: p.isDark
                ? const Color(0xFF5FD08F)
                : const Color(0xFF0E7A43),
            onMarkerTap: (id) {
              if (_routeTo == null) setState(() => _selected = id);
            },
            onMapTap: (_) {
              if (_selected != null) setState(() => _selected = null);
            },
          ),
        ),
        Positioned(
          left: 12,
          right: 12,
          top: 0,
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  top,
                  if (banner != null) ...[
                    const SizedBox(height: 10),
                    _Banner(child: banner),
                  ],
                ],
              ),
            ),
          ),
        ),
        if (_selected == null && _routeTo == null)
          Positioned(
            left: 12,
            right: 12,
            bottom: 12,
            child: SafeArea(
              top: false,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (category != null)
                    Tooltip(
                      message: 'Como descartar ${category.name.toLowerCase()}',
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () => showCategoryGuide(context, category),
                        child: CategoryCircle(
                          color: category.color,
                          iconKey: category.iconKey,
                          size: AppDimens.categoryIndicator + 8,
                          semanticLabel: 'Guia da categoria ${category.name}',
                        ),
                      ),
                    ),
                  const Spacer(),
                  Flexible(
                    flex: 4,
                    child: PillButton(
                      label: 'Cadastrar ponto',
                      compact: true,
                      icon: PhosphorIconsRegular.mapPinPlus,
                      onPressed: _suggest,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Barra flutuante: voltar + etiqueta da categoria.
class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.category,
    required this.name,
    required this.onBack,
  });

  final WasteCategory? category;
  final String name;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final p = context.eco;
    return Material(
      color: p.card,
      elevation: p.isDark ? 0 : 2,
      shadowColor: const Color(0x33000000),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: p.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        height: 56,
        child: Row(
          children: [
            IconButton(
              tooltip: 'Voltar',
              onPressed: onBack,
              icon: Icon(PhosphorIconsBold.arrowLeft, color: p.ink),
            ),
            if (category != null) ...[
              Container(width: 6, height: 32, color: category!.color),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'PONTOS DE COLETA',
                    style: SignText.label.copyWith(
                      color: p.muted,
                      fontSize: 11,
                    ),
                  ),
                  Semantics(
                    header: true,
                    child: Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.listTitle.copyWith(
                        color: p.ink,
                        fontSize: 18,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
          ],
        ),
      ),
    );
  }
}

/// Caminho até o ponto: modo, distância, tempo e atalho para o app de mapas.
class _RouteCard extends StatelessWidget {
  const _RouteCard({
    required this.point,
    required this.route,
    required this.mode,
    required this.loading,
    required this.error,
    required this.needsLocation,
    required this.onMode,
    required this.onClose,
    required this.onRetry,
    required this.onAllowLocation,
    required this.onExternal,
  });

  final CollectionPoint point;
  final RouteResult? route;
  final TravelMode mode;
  final bool loading;
  final String? error;
  final bool needsLocation;
  final ValueChanged<TravelMode> onMode;
  final VoidCallback onClose;
  final VoidCallback onRetry;
  final VoidCallback onAllowLocation;
  final VoidCallback onExternal;

  @override
  Widget build(BuildContext context) {
    final p = context.eco;
    final r = route;
    return Material(
      color: p.bg,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 14, 12, 20),
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'COMO CHEGAR',
                      style: SignText.label.copyWith(color: p.muted),
                    ),
                    const SizedBox(height: 2),
                    Semantics(
                      header: true,
                      child: Text(
                        point.name,
                        style: AppText.screenTitle.copyWith(
                          color: p.ink,
                          fontSize: 22,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Fechar rota',
                onPressed: onClose,
                icon: Icon(PhosphorIconsRegular.x, color: p.muted),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: SegmentedButton<TravelMode>(
              showSelectedIcon: false,
              segments: [
                for (final m in TravelMode.values)
                  ButtonSegment(
                    value: m,
                    icon: Icon(m.icon, size: 20),
                    label: Text(m.label),
                  ),
              ],
              selected: {mode},
              onSelectionChanged: (s) => onMode(s.first),
            ),
          ),
          const SizedBox(height: 16),
          if (loading)
            const Row(
              children: [
                SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                ),
                SizedBox(width: 12),
                Text('Calculando o caminho…', style: AppText.bodyText),
              ],
            )
          else if (error != null) ...[
            Text(error!, style: AppText.bodyText.copyWith(color: p.ink)),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                if (needsLocation)
                  PillButton(
                    label: 'Permitir localização',
                    compact: true,
                    icon: PhosphorIconsRegular.crosshair,
                    onPressed: onAllowLocation,
                  )
                else
                  PillButton(
                    label: 'Tentar de novo',
                    compact: true,
                    onPressed: onRetry,
                  ),
              ],
            ),
          ] else if (r != null)
            Semantics(
              liveRegion: true,
              label: '${mode.label}: ${r.durationLabel}, ${r.distanceLabel}',
              excludeSemantics: true,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    r.durationLabel,
                    style: AppText.screenTitle.copyWith(
                      color: p.primary,
                      fontSize: 30,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      r.distanceLabel,
                      style: AppText.bodyText.copyWith(
                        color: p.muted,
                        fontSize: 17,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 6),
          Text(
            point.address.formatted,
            style: AppText.small.copyWith(color: p.muted),
          ),
          const SizedBox(height: 16),
          Align(
            alignment: Alignment.centerLeft,
            child: PillButton(
              label: 'Abrir no app de mapas',
              compact: true,
              variant: PillVariant.outline,
              icon: PhosphorIconsRegular.arrowSquareOut,
              onPressed: onExternal,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            !AppConfig.useGoogleMaps
                ? 'Caminho calculado com dados do OpenStreetMap. Confira a sinalização no trajeto.'
                : mode == TravelMode.car
                ? 'Caminho calculado pelo Google Maps. Confira a sinalização no trajeto.'
                // Aviso exigido pelo Google para trajetos a pé e de bicicleta.
                : 'Caminho calculado pelo Google Maps. Pode haver trechos sem calçada ou ciclovia: confira antes de seguir.',
            style: AppText.small.copyWith(color: p.muted, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = context.eco;
    return Center(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 420),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: p.card,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: p.line),
        ),
        child: DefaultTextStyle.merge(
          style: TextStyle(color: p.ink),
          child: child,
        ),
      ),
    );
  }
}
