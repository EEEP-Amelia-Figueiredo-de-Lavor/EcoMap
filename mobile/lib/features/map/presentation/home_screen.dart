import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/eco_icons.dart';

import '../../../app/routes.dart';
import '../../../core/location/location_service.dart';
import '../../../core/map/eco_map_view.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/theme/palette.dart';
import '../../../core/widgets/b_shell.dart';
import '../../../core/widgets/category_circle.dart';
import '../../../core/widgets/states.dart';
import '../../admin/data/admin_repository.dart';
import '../../auth/presentation/session.dart';
import '../data/map_repository.dart';
import '../domain/models.dart';
import 'address_search_sheet.dart';
import 'location_controller.dart';

/// Versão B: mapa em tela cheia. No celular, um painel fixo embaixo traz as
/// categorias ("O que você vai descartar?"); no desktop, o painel fica à
/// esquerda, ao lado do trilho de navegação.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key, this.choosing = false});

  /// Abre o painel já com a lista completa de categorias.
  final bool choosing;

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final _map = EcoMapController();
  late bool _expanded = widget.choosing;

  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(mapLocationProvider.notifier).ensure());
  }

  Future<void> _searchAddress() async {
    final pick = await showAddressSearch(
      context,
      near: ref.read(mapLocationProvider).center,
    );
    if (pick == null || !mounted) return;
    ref.read(mapLocationProvider.notifier).setManual(pick.position, pick.label);
    _map.moveCamera(pick.position, zoom: 15);
  }

  void _backToDevice() {
    final location = ref.read(mapLocationProvider);
    ref.read(mapLocationProvider.notifier).clearManual();
    final device = location.device;
    if (device != null) _map.moveCamera(device);
  }

  void _openCategory(WasteCategory category) {
    context.push(Routes.pointsOf(category.slug), extra: category);
  }

  void _newPoint() => context.push(Routes.suggest);

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(sessionProvider).user;
    final location = ref.watch(mapLocationProvider);
    final pending = user != null && user.can('collection_points.review')
        ? ref.watch(adminDashboardProvider).value?.pendingSuggestions ?? 0
        : 0;
    final wide = MediaQuery.sizeOf(context).width >= BShell.wideBreakpoint;

    final search = _SearchBar(
      label: location.manualLabel ?? 'Buscar endereço',
      manual: location.manual != null,
      onSearch: _searchAddress,
      onBackToDevice: _backToDevice,
    );

    return PopScope(
      canPop: !_expanded,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _expanded) setState(() => _expanded = false);
      },
      child: BShell(
        current: BDestination.map,
        child: wide
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    width: 400,
                    child: SafeArea(
                      child: _Panel(
                        name: user?.firstName ?? '',
                        pending: pending,
                        header: search,
                        vertical: true,
                        onSelected: _openCategory,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Stack(
                      children: [
                        Positioned.fill(child: _mapArea(location)),
                        Positioned(
                          right: 24,
                          bottom: 40,
                          child: _NewPointButton(onPressed: _newPoint),
                        ),
                      ],
                    ),
                  ),
                ],
              )
            : Stack(
                children: [
                  Positioned.fill(child: _mapArea(location)),
                  Positioned(
                    left: 12,
                    right: 12,
                    top: 0,
                    child: SafeArea(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: search,
                      ),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        if (!_expanded)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(0, 0, 16, 12),
                            child: _NewPointButton(onPressed: _newPoint),
                          ),
                        _Panel(
                          name: user?.firstName ?? '',
                          pending: pending,
                          vertical: _expanded,
                          onToggle: () =>
                              setState(() => _expanded = !_expanded),
                          onSelected: _openCategory,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _mapArea(MapLocationState location) {
    final p = context.eco;
    final center = location.center;
    if (center == null) {
      if (location.loading || location.status == null) {
        return ColoredBox(
          color: p.surface,
          child: const LoadingMessage(text: 'Buscando sua localização…'),
        );
      }
      return ColoredBox(
        color: p.surface,
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.only(top: 80, bottom: 260),
            child: StateMessage(
              icon: PhosphorIconsRegular.mapPinSimpleArea,
              message: location.status == LocationStatus.serviceDisabled
                  ? 'A localização do aparelho está desligada. Ligue para ver os pontos perto de você.'
                  : 'Sem acesso à sua localização, não dá para mostrar os pontos perto de você.',
              actionLabel: 'Permitir localização',
              onAction: () => ref.read(mapLocationProvider.notifier).allow(),
              secondary: TextButton(
                onPressed: _searchAddress,
                child: const Text('Buscar por endereço'),
              ),
            ),
          ),
        ),
      );
    }
    return EcoMapView(
      EcoMapProps(
        initialCenter: center,
        initialZoom: 15,
        userLocation: location.device,
        controller: _map,
      ),
    );
  }
}

/// Barra de busca flutuante (celular) ou no topo do painel (desktop).
class _SearchBar extends StatelessWidget {
  const _SearchBar({
    required this.label,
    required this.manual,
    required this.onSearch,
    required this.onBackToDevice,
  });

  final String label;
  final bool manual;
  final VoidCallback onSearch;
  final VoidCallback onBackToDevice;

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
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              button: true,
              label: 'Buscar por endereço',
              excludeSemantics: true,
              child: InkWell(
                onTap: onSearch,
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  height: 52,
                  child: Row(
                    children: [
                      const SizedBox(width: 14),
                      Icon(
                        PhosphorIconsRegular.magnifyingGlass,
                        color: p.muted,
                        size: 22,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.bodyText.copyWith(
                            color: manual ? p.ink : p.muted,
                            fontSize: 16,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (manual)
            IconButton(
              tooltip: 'Voltar para a minha localização',
              onPressed: onBackToDevice,
              icon: Icon(PhosphorIconsRegular.crosshair, color: p.primary),
            ),
          const SizedBox(width: 4),
        ],
      ),
    );
  }
}

/// Painel "O que você vai descartar?" com as categorias como etiquetas de
/// lixeira (cores da coleta seletiva).
class _Panel extends ConsumerWidget {
  const _Panel({
    required this.name,
    required this.pending,
    required this.vertical,
    required this.onSelected,
    this.onToggle,
    this.header,
  });

  final String name;
  final int pending;
  final bool vertical;
  final ValueChanged<WasteCategory> onSelected;
  final VoidCallback? onToggle;
  final Widget? header;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.eco;
    final categories = ref.watch(wasteCategoriesProvider);
    final docked = header != null; // desktop: painel lateral inteiro

    final list = categories.when(
      loading: () => const SizedBox(
        height: 120,
        child: LoadingMessage(text: 'Carregando categorias…'),
      ),
      error: (e, _) => ErrorMessage(
        error: e,
        onRetry: () => ref.invalidate(wasteCategoriesProvider),
      ),
      data: (items) {
        if (items.isEmpty) {
          return const StateMessage(
            icon: PhosphorIconsRegular.recycle,
            message: 'Nenhuma categoria disponível no momento.',
          );
        }
        if (!vertical) {
          return SizedBox(
            height: 112,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, i) =>
                  _BinTile(category: items[i], onTap: onSelected),
            ),
          );
        }
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: Column(
            children: [
              for (final c in items) _BinRow(category: c, onTap: onSelected),
            ],
          ),
        );
      },
    );

    final top = <Widget>[
      if (pending > 0)
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          child: _PendingBanner(pending: pending),
        ),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 12, 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'OLÁ, ${name.toUpperCase()}',
                    style: SignText.label.copyWith(color: p.muted),
                  ),
                  const SizedBox(height: 2),
                  Semantics(
                    header: true,
                    child: Text(
                      'O que você vai descartar?',
                      style: AppText.screenTitle.copyWith(
                        color: p.ink,
                        fontSize: 24,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (onToggle != null)
              TextButton(
                onPressed: onToggle,
                child: Text(vertical ? 'Menos' : 'Ver todas'),
              ),
          ],
        ),
      ),
    ];

    if (docked) {
      return DecoratedBox(
        decoration: BoxDecoration(
          color: p.bg,
          border: Border(right: BorderSide(color: p.line)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
              child: header,
            ),
            ...top,
            Expanded(child: list),
          ],
        ),
      );
    }

    return Material(
      color: p.bg,
      elevation: 8,
      shadowColor: const Color(0x40000000),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.7,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                margin: const EdgeInsets.only(top: 8, bottom: 12),
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: p.line,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            ...top,
            Flexible(child: list),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }
}

class _PendingBanner extends StatelessWidget {
  const _PendingBanner({required this.pending});

  final int pending;

  @override
  Widget build(BuildContext context) {
    final p = context.eco;
    return Material(
      color: p.primarySoft,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: () => context.push('${Routes.admin}/approvals'),
        borderRadius: BorderRadius.circular(10),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                Icon(
                  PhosphorIconsRegular.clockCounterClockwise,
                  color: p.primary,
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    pending == 1
                        ? '1 ponto aguardando aprovação'
                        : '$pending pontos aguardando aprovação',
                    style: AppText.label.copyWith(
                      color: p.ink,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                Icon(PhosphorIconsRegular.caretRight, color: p.muted, size: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Etiqueta de lixeira (rolagem horizontal no celular).
class _BinTile extends StatelessWidget {
  const _BinTile({required this.category, required this.onTap});

  final WasteCategory category;
  final ValueChanged<WasteCategory> onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.eco;
    return Semantics(
      button: true,
      label: category.name,
      excludeSemantics: true,
      child: Material(
        color: p.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: p.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => onTap(category),
          child: SizedBox(
            width: 104,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(height: 6, color: category.color),
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 10, 10, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CategoryCircle(
                        color: category.color,
                        iconKey: category.iconKey,
                        size: 36,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        category.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.label.copyWith(
                          color: p.ink,
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                          height: 1.15,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Linha de categoria (lista completa e painel do desktop).
class _BinRow extends StatelessWidget {
  const _BinRow({required this.category, required this.onTap});

  final WasteCategory category;
  final ValueChanged<WasteCategory> onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.eco;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: p.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: p.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => onTap(category),
          child: Row(
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  child: Row(
                    children: [
                      CategoryCircle(
                        color: category.color,
                        iconKey: category.iconKey,
                        size: 40,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(
                          category.name,
                          style: AppText.listTitle.copyWith(
                            color: p.ink,
                            fontSize: 18,
                          ),
                        ),
                      ),
                      Icon(
                        PhosphorIconsRegular.caretRight,
                        color: p.muted,
                        size: 18,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Novo ponto": abre o cadastro (endereço, o que aceita, horário e contato).
/// A equipe confere antes de o ponto aparecer no mapa.
class _NewPointButton extends StatelessWidget {
  const _NewPointButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final p = context.eco;
    return Tooltip(
      message: 'Cadastrar um novo ponto de coleta',
      child: Material(
        color: p.primary,
        elevation: p.isDark ? 0 : 3,
        shadowColor: const Color(0x40000000),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    PhosphorIconsRegular.mapPinPlus,
                    color: p.onPrimary,
                    size: 22,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Novo ponto',
                    style: AppText.buttonSmall.copyWith(
                      color: p.onPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
