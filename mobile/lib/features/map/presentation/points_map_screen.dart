import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/eco_icons.dart';

import '../../../app/routes.dart';
import '../../../core/map/eco_map_view.dart';
import '../../../core/map/geo.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/widgets/category_circle.dart';
import '../../../core/widgets/layout.dart';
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

  @override
  Widget build(BuildContext context) {
    final categories = ref.watch(wasteCategoriesProvider).value;
    final category = _category(categories);
    final location = ref.watch(mapLocationProvider);
    final color = category?.color ?? AppColors.primary;
    final name = category?.name ?? '';

    return PopScope(
      canPop: _selected == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _selected != null) setState(() => _selected = null);
      },
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              EcoHeader(
                title: 'PONTOS DE COLETA',
                titleStyle: AppText.sectionTitle,
                trailing: CloseCircleButton(
                  onPressed: () {
                    if (context.canPop()) {
                      context.pop();
                    } else {
                      context.go(Routes.chooseWaste);
                    }
                  },
                ),
              ),
              Expanded(
                flex: _selected == null ? 1 : 11,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(6, 0, 6, 6),
                  child: MapFrame(
                    child: _mapArea(location, color, name, category),
                  ),
                ),
              ),
              if (_selected != null)
                Expanded(
                  flex: 9,
                  child: PointDetailsPanel(
                    uuid: _selected!,
                    onClose: () => setState(() => _selected = null),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _mapArea(
    MapLocationState location,
    Color color,
    String name,
    WasteCategory? category,
  ) {
    final center = widget.center ?? location.center;
    if (center == null) {
      if (location.loading || location.status == null) {
        return const ColoredBox(
          color: AppColors.surface,
          child: LoadingMessage(text: 'Buscando sua localização…'),
        );
      }
      return ColoredBox(
        color: AppColors.surface,
        child: SingleChildScrollView(
          child: StateMessage(
            icon: PhosphorIconsRegular.mapPinSimpleArea,
            message: 'Sem acesso à sua localização, não dá para mostrar os pontos perto de você.',
            actionLabel: 'Permitir localização',
            onAction: () => ref.read(mapLocationProvider.notifier).allow(),
          ),
        ),
      );
    }

    final markers = [
      for (final p in _points)
        MapMarker(
          id: p.uuid,
          position: p.position,
          color: color,
          title: p.name,
        ),
    ];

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
            onMarkerTap: (id) => setState(() => _selected = id),
            onMapTap: (_) {
              if (_selected != null) setState(() => _selected = null);
            },
          ),
        ),
        if (_loading)
          const Positioned(
            top: 16,
            left: 16,
            right: 16,
            child: _Banner(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  ),
                  SizedBox(width: 10),
                  Flexible(
                    child: Text(
                      'Buscando pontos perto de você…',
                      style: AppText.small,
                    ),
                  ),
                ],
              ),
            ),
          )
        else if (_error != null)
          Positioned(
            top: 16,
            left: 16,
            right: 16,
            child: _Banner(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    friendlyError(_error!),
                    style: AppText.small,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  ChoicePill(
                    label: 'Tentar de novo',
                    selected: false,
                    onTap: _lastBounds == null
                        ? null
                        : () => _load(_lastBounds!),
                  ),
                ],
              ),
            ),
          )
        else if (_lastBounds != null && _points.isEmpty)
          Positioned(
            top: 16,
            left: 16,
            right: 16,
            child: _Banner(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Nenhum ponto para ${name.toUpperCase()} nesta área.',
                    style: AppText.small,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.center,
                    children: [
                      ChoicePill(
                        label: 'Ampliar busca',
                        selected: false,
                        onTap: _expand,
                      ),
                      ChoicePill(
                        label: 'Sugerir um ponto',
                        selected: false,
                        onTap: _suggest,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          )
        else if (_clamped)
          const Positioned(
            top: 16,
            left: 16,
            right: 16,
            child: _Banner(
              child: Text(
                'Aproxime o mapa para ver todos os pontos da área.',
                style: AppText.small,
                textAlign: TextAlign.center,
              ),
            ),
          ),
        if (_selected == null) ...[
          Positioned(
            left: 12,
            bottom: 12,
            child: category == null
                ? const SizedBox.shrink()
                : Tooltip(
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
          ),
          Positioned(
            right: 12,
            bottom: 18,
            left: 88,
            child: Align(
              alignment: Alignment.centerRight,
              child: PillButton(
                label: 'Não achou? Sugira um ponto',
                compact: true,
                uppercase: false,
                variant: PillVariant.outline,
                onPressed: _suggest,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 420),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.textPrimary, width: 1.5),
        ),
        child: child,
      ),
    );
  }
}
