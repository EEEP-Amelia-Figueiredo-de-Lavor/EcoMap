import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/eco_icons.dart';

import '../../../app/routes.dart';
import '../../../core/map/eco_map_view.dart';
import '../../../core/map/geo.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/theme/palette.dart';
import '../../../core/utils/dates.dart';
import '../../../core/widgets/category_circle.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/layout.dart';
import '../../../core/widgets/pill_button.dart';
import '../../../core/widgets/pill_field.dart';
import '../../../core/widgets/states.dart';
import '../../auth/presentation/session.dart';
import '../../map/data/map_repository.dart';
import '../../map/presentation/address_search_sheet.dart';
import '../../map/presentation/location_controller.dart';
import '../../suggestions/presentation/point_form.dart';
import '../data/admin_repository.dart';
import '../domain/admin_models.dart';
import 'admin_common.dart';

/// Lista administrativa de pontos de coleta.
class AdminPointsScreen extends ConsumerStatefulWidget {
  const AdminPointsScreen({super.key});

  @override
  ConsumerState<AdminPointsScreen> createState() => _AdminPointsScreenState();
}

class _AdminPointsScreenState extends ConsumerState<AdminPointsScreen> {
  final _search = TextEditingController();
  Timer? _debounce;
  String _query = '';
  String? _status;
  int _refresh = 0;

  static const _statuses = [
    (null, 'Todos'),
    ('active', 'Ativos'),
    ('inactive', 'Inativos'),
    ('pending', 'Em avaliação'),
    ('rejected', 'Recusados'),
  ];

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _open(String path) async {
    await context.push(path);
    if (mounted) setState(() => _refresh++);
  }

  @override
  Widget build(BuildContext context) {
    final canManage =
        ref.watch(sessionProvider).user?.can('collection_points.manage') ??
        false;
    return PermissionGate(
      permission: 'collection_points.view',
      title: 'Pontos de coleta',
      child: EcoPage(
        title: 'Pontos de coleta',
        titleStyle: AppText.sectionTitle,
        trailing: canManage
            ? NewButton(onPressed: () => _open('${Routes.admin}/points/new'))
            : null,
        children: [
          SearchPill(
            controller: _search,
            hint: 'Buscar por nome ou endereço',
            onChanged: (v) {
              _debounce?.cancel();
              _debounce = Timer(
                const Duration(milliseconds: 400),
                () => setState(() => _query = v.trim()),
              );
            },
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final s in _statuses)
                ChoicePill(
                  label: s.$2,
                  selected: _status == s.$1,
                  onTap: () => setState(() => _status = s.$1),
                ),
            ],
          ),
          const SizedBox(height: 12),
          PagedList<AdminPoint>(
            resetKey: '$_query|$_status|$_refresh',
            emptyIcon: PhosphorIconsRegular.mapPin,
            emptyMessage: 'Nenhum ponto encontrado.',
            header: (total) => Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                total == 1 ? '1 ponto' : '$total pontos',
                style: context.mutedText,
              ),
            ),
            load: (page) => ref
                .read(adminRepositoryProvider)
                .points(
                  status: _status,
                  search: _query.isEmpty ? null : _query,
                  page: page,
                ),
            itemBuilder: (context, p, _) => InkWell(
              onTap: () => p.isPending
                  ? _open('${Routes.admin}/approvals/${p.uuid}')
                  : _open('${Routes.admin}/points/${p.uuid}'),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(p.name, style: AppText.listTitle),
                          Text(
                            [
                              p.pointTypeLabel,
                              p.address.short,
                            ].where((e) => e.isNotEmpty).join(' · '),
                            style: context.mutedText,
                          ),
                          const SizedBox(height: 4),
                          Wrap(
                            spacing: 4,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              TagChip(
                                label: p.statusLabel,
                                icon: pointStatusIcon(p.status),
                                color: pointStatusColor(context, p.status),
                              ),
                              for (final c in p.categories.take(6))
                                CategoryCircle(
                                  color: c.color,
                                  iconKey: c.iconKey,
                                  size: 24,
                                  semanticLabel: c.name,
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const Icon(PhosphorIconsRegular.caretRight),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Cadastro e edição de ponto pelo administrador.
class PointEditorScreen extends ConsumerStatefulWidget {
  const PointEditorScreen({super.key, this.uuid});

  /// `null` para um novo ponto.
  final String? uuid;

  @override
  ConsumerState<PointEditorScreen> createState() => _PointEditorScreenState();
}

class _PointEditorScreenState extends ConsumerState<PointEditorScreen> {
  final _map = EcoMapController();
  PointDraft? _draft;
  AdminPoint? _point;
  Object? _error;
  bool _saving = false;
  bool _geocoding = false;
  Map<String, String?> _errors = const {};

  bool get _isNew => widget.uuid == null;

  @override
  void initState() {
    super.initState();
    if (_isNew) {
      _draft = PointDraft();
      Future.microtask(() => ref.read(mapLocationProvider.notifier).ensure());
    } else {
      _load();
    }
  }

  @override
  void dispose() {
    _draft?.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final p = await ref.read(adminRepositoryProvider).point(widget.uuid!);
      if (!mounted) return;
      _draft?.dispose();
      setState(() {
        _point = p;
        _draft = PointDraft.fromPoint(
          name: p.name,
          description: p.description,
          pointType: p.pointType,
          address: p.address,
          position: p.position,
          phone: p.phone,
          email: p.email,
          website: p.website,
          categories: p.categories,
          schedules: p.schedules,
        );
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _geocode(GeoPoint p) async {
    setState(() => _geocoding = true);
    try {
      final a = await ref.read(mapRepositoryProvider).reverseGeocode(p);
      if (mounted) setState(() => _draft!.applyAddress(a));
    } on ApiException catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _geocoding = false);
    }
  }

  Future<void> _searchAddress() async {
    final pick = await showAddressSearch(
      context,
      near: _draft?.position ?? ref.read(mapLocationProvider).center,
    );
    if (pick == null || !mounted) return;
    setState(() {
      _draft!.position = pick.position;
      _draft!.applyAddress(pick.address);
    });
    _map.moveCamera(pick.position, zoom: 17);
  }

  Future<void> _save() async {
    final draft = _draft!;
    final errors = <String, String?>{};
    if (draft.name.text.trim().length < 3) {
      errors['name'] = 'Informe o nome do local.';
    }
    if (draft.position == null) {
      errors['latitude'] = 'Marque o local no mapa.';
    }
    if (draft.street.text.trim().isEmpty) errors['street'] = 'Informe a rua.';
    if (draft.city.text.trim().isEmpty) errors['city'] = 'Informe a cidade.';
    if (draft.state.text.trim().length != 2) {
      errors['state'] = 'UF com 2 letras.';
    }
    if (draft.categories.isEmpty) {
      errors['categories'] = 'Escolha ao menos uma categoria.';
    }
    final scheduleError = draft.scheduleError();
    if (scheduleError != null) errors['schedules'] = scheduleError;
    setState(() => _errors = errors);
    if (errors.isNotEmpty) {
      showMessage(context, errors.values.first!);
      return;
    }
    setState(() => _saving = true);
    try {
      final repo = ref.read(adminRepositoryProvider);
      if (_isNew) {
        await repo.createPoint(draft.toPayload());
      } else {
        await repo.updatePoint(widget.uuid!, draft.toPayload());
      }
      if (!mounted) return;
      showMessage(context, _isNew ? 'Ponto cadastrado.' : 'Ponto atualizado.');
      context.pop();
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.isValidation) {
        setState(
          () => _errors = {
            for (final k in e.fieldErrors.keys) k: e.fieldError(k),
          },
        );
      }
      showError(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _toggleActive() async {
    final p = _point!;
    final activate = p.status != 'active';
    final ok = await confirmAction(
      context,
      title: activate ? 'Ativar ponto?' : 'Desativar ponto?',
      message: activate
          ? 'O ponto volta a aparecer no mapa.'
          : 'O ponto deixa de aparecer no mapa, mas continua cadastrado.',
      confirmLabel: activate ? 'Ativar' : 'Desativar',
      destructive: !activate,
    );
    if (!ok || !mounted) return;
    try {
      final repo = ref.read(adminRepositoryProvider);
      final updated = activate
          ? await repo.activatePoint(p.uuid)
          : await repo.deactivatePoint(p.uuid);
      if (!mounted) return;
      setState(() => _point = updated);
      showMessage(context, activate ? 'Ponto ativado.' : 'Ponto desativado.');
    } on ApiException catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _delete() async {
    final ok = await confirmAction(
      context,
      title: 'Excluir ponto?',
      message: 'O ponto "${_point!.name}" será removido do sistema.',
      confirmLabel: 'Excluir',
      destructive: true,
    );
    if (!ok || !mounted) return;
    try {
      await ref.read(adminRepositoryProvider).deletePoint(_point!.uuid);
      if (!mounted) return;
      showMessage(context, 'Ponto excluído.');
      context.pop();
    } on ApiException catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final canManage =
        ref.watch(sessionProvider).user?.can('collection_points.manage') ??
        false;
    final title = _isNew ? 'Novo ponto' : 'Editar ponto';
    if (_error != null) {
      return EcoPage(
        title: title,
        titleStyle: AppText.sectionTitle,
        children: [ErrorMessage(error: _error!, onRetry: _load)],
      );
    }
    final draft = _draft;
    if (draft == null) {
      return EcoPage(
        title: title,
        titleStyle: AppText.sectionTitle,
        children: const [LoadingMessage()],
      );
    }
    final location = ref.watch(mapLocationProvider);
    final center = draft.position ?? location.center;
    final categories = ref.watch(wasteCategoriesProvider).value ?? const [];
    final point = _point;

    return EcoPage(
      title: title,
      titleStyle: AppText.sectionTitle,
      bottom: canManage
          ? Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: PillButton(
                label: 'Salvar',
                loading: _saving,
                onPressed: _save,
              ),
            )
          : null,
      children: [
        if (point != null) ...[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              TagChip(
                label: point.statusLabel,
                icon: pointStatusIcon(point.status),
                color: pointStatusColor(context, point.status),
              ),
              if (point.updatedAt != null)
                Text(
                  'Atualizado ${Dates.relative(point.updatedAt)}',
                  style: AppText.small,
                ),
            ],
          ),
          const SizedBox(height: 12),
        ],
        SizedBox(
          height: 280,
          child: MapFrame(
            child: center == null
                ? ColoredBox(
                    color: context.eco.surface,
                    child: Center(
                      child: PillButton(
                        label: 'Buscar endereço',
                        compact: true,
                        uppercase: false,
                        icon: PhosphorIconsRegular.magnifyingGlass,
                        onPressed: _searchAddress,
                      ),
                    ),
                  )
                : EcoMapView(
                    EcoMapProps(
                      initialCenter: center,
                      initialZoom: draft.position == null ? 14 : 17,
                      controller: _map,
                      pin: draft.position,
                      pinDraggable: canManage,
                      onMapTap: canManage
                          ? (p) {
                              setState(() => draft.position = p);
                              _geocode(p);
                            }
                          : null,
                      onPinMoved: (p) {
                        setState(() => draft.position = p);
                        _geocode(p);
                      },
                    ),
                  ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          canManage
              ? 'Toque no mapa ou arraste o marcador para posicionar o ponto.'
              : 'Você pode apenas visualizar este ponto.',
          style: _errors['latitude'] != null
              ? context.errorText
              : context.mutedText,
        ),
        if (canManage) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              PillButton(
                label: 'Buscar endereço',
                compact: true,
                uppercase: false,
                variant: PillVariant.outline,
                icon: PhosphorIconsRegular.magnifyingGlass,
                onPressed: _searchAddress,
              ),
              if (_geocoding)
                const Padding(
                  padding: EdgeInsets.all(10),
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  ),
                ),
            ],
          ),
        ],
        const SizedBox(height: 16),
        IgnorePointer(
          ignoring: !canManage,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FormSection(
                title: 'Dados do local',
                children: [
                  PillField(
                    label: 'Nome:',
                    controller: draft.name,
                    errorText: _errors['name'],
                  ),
                  const SizedBox(height: 10),
                  PointTypeField(
                    value: draft.pointType,
                    errorText: _errors['point_type'],
                    onChanged: (v) => setState(() => draft.pointType = v),
                  ),
                  const SizedBox(height: 10),
                  PillField(
                    label: 'Descrição (opcional):',
                    controller: draft.description,
                    minLines: 2,
                    maxLines: 5,
                    errorText: _errors['description'],
                  ),
                ],
              ),
              FormSection(
                title: 'Endereço',
                children: [AddressFields(draft: draft, errors: _errors)],
              ),
              FormSection(
                title: 'Contato',
                initiallyExpanded: false,
                children: [
                  PillField(
                    label: 'Telefone (opcional):',
                    controller: draft.phone,
                    keyboardType: TextInputType.phone,
                    errorText: _errors['phone'],
                  ),
                  const SizedBox(height: 10),
                  PillField(
                    label: 'E-mail (opcional):',
                    controller: draft.email,
                    keyboardType: TextInputType.emailAddress,
                    errorText: _errors['email'],
                  ),
                  const SizedBox(height: 10),
                  PillField(
                    label: 'Site (opcional):',
                    controller: draft.website,
                    keyboardType: TextInputType.url,
                    errorText: _errors['website'],
                  ),
                ],
              ),
              FormSection(
                title: 'Categorias aceitas',
                children: [
                  CategoryMultiSelect(
                    categories: categories,
                    draft: draft,
                    errorText: _errors['categories'],
                    onChanged: () => setState(() {}),
                  ),
                ],
              ),
              FormSection(
                title: 'Horários',
                initiallyExpanded: false,
                children: [
                  ScheduleEditor(
                    draft: draft,
                    errorText: _errors['schedules'],
                    onChanged: () => setState(() {}),
                  ),
                ],
              ),
            ],
          ),
        ),
        if (point != null && canManage) ...[
          const SizedBox(height: 8),
          if (point.status == 'active' || point.status == 'inactive')
            PillButton(
              label: point.status == 'active'
                  ? 'Desativar ponto'
                  : 'Ativar ponto',
              variant: point.status == 'active'
                  ? PillVariant.dangerOutline
                  : PillVariant.outline,
              uppercase: false,
              onPressed: _toggleActive,
            ),
          const SizedBox(height: 8),
          PillButton(
            label: 'Excluir ponto',
            variant: PillVariant.danger,
            uppercase: false,
            onPressed: _delete,
          ),
        ],
      ],
    );
  }
}
