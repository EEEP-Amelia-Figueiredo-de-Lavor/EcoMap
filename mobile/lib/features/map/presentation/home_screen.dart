import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/eco_icons.dart';

import '../../../app/routes.dart';
import '../../../core/location/location_service.dart';
import '../../../core/map/eco_map_view.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/widgets/category_circle.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/layout.dart';
import '../../../core/widgets/pill_button.dart';
import '../../../core/widgets/states.dart';
import '../../admin/data/admin_repository.dart';
import '../../auth/presentation/session.dart';
import '../data/map_repository.dart';
import '../domain/models.dart';
import 'address_search_sheet.dart';
import 'location_controller.dart';

/// Telas 02 e 03 do design: "Você está aqui:" e "Escolha seu lixo".
/// A escolha da categoria abre sobre o mesmo mapa, esmaecido.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key, this.choosing = false});

  final bool choosing;

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final _map = EcoMapController();
  late bool _choosing = widget.choosing;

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

  void _openCategory(WasteCategory category) {
    context.push(Routes.pointsOf(category.slug), extra: category);
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(sessionProvider).user;
    final location = ref.watch(mapLocationProvider);
    final pending = user != null && user.can('collection_points.review')
        ? ref.watch(adminDashboardProvider).value?.pendingSuggestions ?? 0
        : 0;

    return PopScope(
      canPop: !_choosing,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _choosing) setState(() => _choosing = false);
      },
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              EcoHeader(
                title: _choosing ? 'Escolha seu lixo' : 'Você está aqui:',
                trailing: _choosing
                    ? CloseCircleButton(
                        onPressed: () => setState(() => _choosing = false),
                      )
                    : (location.manual != null
                          ? IconButton(
                              tooltip: 'Voltar para a minha localização',
                              onPressed: () {
                                ref
                                    .read(mapLocationProvider.notifier)
                                    .clearManual();
                                final device = location.device;
                                if (device != null) _map.moveCamera(device);
                              },
                              icon: const Icon(
                                PhosphorIconsRegular.crosshair,
                                color: AppColors.primary,
                              ),
                            )
                          : IconButton(
                              tooltip: 'Buscar por endereço',
                              onPressed: _searchAddress,
                              icon: const Icon(
                                PhosphorIconsRegular.magnifyingGlass,
                                color: AppColors.primary,
                              ),
                            )),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Stack(
                    children: [
                      Positioned.fill(
                        bottom: 28,
                        child: MapFrame(child: _mapArea(location)),
                      ),
                      if (_choosing)
                        Positioned.fill(
                          bottom: 28,
                          child: _CategoryPanel(onSelected: _openCategory),
                        ),
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        child: Center(
                          child: PillButton(
                            label: 'Descartar agora',
                            onPressed: () {
                              if (_choosing) {
                                showMessage(
                                  context,
                                  'Escolha uma categoria na lista.',
                                );
                              } else {
                                setState(() => _choosing = true);
                              }
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (!_choosing)
                _Greeting(name: user?.firstName ?? '', pending: pending),
              if (_choosing) const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  Widget _mapArea(MapLocationState location) {
    final center = location.center;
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
          child: Padding(
            padding: const EdgeInsets.only(top: 24, bottom: 40),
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
    return Stack(
      fit: StackFit.expand,
      children: [
        IgnorePointer(
          ignoring: _choosing,
          child: EcoMapView(
            EcoMapProps(
              initialCenter: center,
              initialZoom: 15,
              userLocation: location.device,
              controller: _map,
            ),
          ),
        ),
        if (_choosing)
          const IgnorePointer(child: ColoredBox(color: Color(0xB3F4FFEB))),
      ],
    );
  }
}

class _Greeting extends StatelessWidget {
  const _Greeting({required this.name, required this.pending});

  final String name;
  final int pending;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (pending > 0)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: InkWell(
                onTap: () => context.push('${Routes.admin}/approvals'),
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.primary, width: 1.5),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        PhosphorIconsRegular.clockCounterClockwise,
                        color: AppColors.primary,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          pending == 1
                              ? '1 ponto aguardando aprovação'
                              : '$pending pontos aguardando aprovação',
                          style: AppText.small.copyWith(
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                      const Icon(
                        PhosphorIconsRegular.caretRight,
                        color: AppColors.primary,
                        size: 16,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          Row(
            children: [
              Semantics(
                button: true,
                label: 'Abrir meu perfil',
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () => context.push(Routes.profile),
                  child: InitialAvatar(name: name),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Olá, $name!', style: AppText.label),
                    const Text(
                      'Saiba onde descartar seu lixo corretamente!',
                      style: AppText.label,
                    ),
                    InkWell(
                      onTap: () => context.push(Routes.learn),
                      child: const Padding(
                        padding: EdgeInsets.symmetric(vertical: 6),
                        child: Text(
                          'Aprenda a descartar →',
                          style: AppText.link,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Lista de categorias sobre o mapa esmaecido (tela 03).
class _CategoryPanel extends ConsumerWidget {
  const _CategoryPanel({required this.onSelected});

  final ValueChanged<WasteCategory> onSelected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categories = ref.watch(wasteCategoriesProvider);
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 60, 10, 60),
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Container(
            decoration: BoxDecoration(
              color: AppColors.surface.withValues(alpha: 0.88),
              borderRadius: BorderRadius.circular(24),
            ),
            child: categories.when(
              loading: () => const SizedBox(
                height: 160,
                child: LoadingMessage(text: 'Carregando categorias…'),
              ),
              error: (e, _) => ErrorMessage(
                error: e,
                onRetry: () => ref.invalidate(wasteCategoriesProvider),
              ),
              data: (list) => list.isEmpty
                  ? const StateMessage(
                      icon: PhosphorIconsRegular.recycle,
                      message: 'Nenhuma categoria disponível no momento.',
                    )
                  : ListView.builder(
                      shrinkWrap: true,
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      itemCount: list.length,
                      itemBuilder: (context, i) {
                        final c = list[i];
                        return InkWell(
                          onTap: () => onSelected(c),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 6,
                            ),
                            child: Row(
                              children: [
                                CategoryCircle(
                                  color: c.color,
                                  iconKey: c.iconKey,
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Text(
                                    c.name.toUpperCase(),
                                    style: AppText.categoryName,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
