import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/eco_icons.dart';

import '../../../app/routes.dart';
import '../../../core/map/eco_map_view.dart';
import '../../../core/map/geo.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/utils/dates.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/layout.dart';
import '../../../core/widgets/pill_button.dart';
import '../../../core/widgets/pill_field.dart';
import '../../../core/widgets/states.dart';
import '../../map/data/map_repository.dart';
import '../../suggestions/presentation/point_form.dart';
import '../data/admin_repository.dart';
import '../domain/admin_models.dart';
import 'admin_common.dart';

/// Campos de cada seção (para marcar "Corrigido").
const _sectionKeys = {
  'location': [
    'latitude',
    'longitude',
    'street',
    'number',
    'complement',
    'neighborhood',
    'city',
    'state',
    'postal_code',
  ],
  'data': ['name', 'description', 'point_type', 'phone', 'email', 'website'],
  'categories': ['categories'],
  'schedules': ['schedules'],
};

/// Avaliação de uma sugestão (seção 8.3).
class ReviewScreen extends ConsumerStatefulWidget {
  const ReviewScreen({super.key, required this.uuid});

  final String uuid;

  @override
  ConsumerState<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends ConsumerState<ReviewScreen> {
  final _map = EcoMapController();
  AdminPoint? _point;
  PointDraft? _draft;
  Map<String, String> _original = const {};
  List<AdminPoint> _nearby = const [];
  Object? _error;
  bool _busy = false;
  bool _geocoding = false;
  Map<String, String?> _fieldErrors = const {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _draft?.dispose();
    super.dispose();
  }

  Map<String, String> _snapshot(PointDraft d) => {
    for (final e in d.toPayload().entries) e.key: jsonEncode(e.value),
  };

  Future<void> _load() async {
    setState(() {
      _error = null;
      _point = null;
    });
    final repo = ref.read(adminRepositoryProvider);
    try {
      final point = await repo.point(widget.uuid);
      List<AdminPoint> nearby = const [];
      try {
        nearby = await repo.nearby(widget.uuid);
      } on ApiException {
        // A lista de próximos é auxiliar; a avaliação segue sem ela.
      }
      if (!mounted) return;
      final draft = PointDraft.fromPoint(
        name: point.name,
        description: point.description,
        pointType: point.pointType,
        address: point.address,
        position: point.position,
        phone: point.phone,
        email: point.email,
        website: point.website,
        categories: point.categories,
        schedules: point.schedules,
      );
      _draft?.dispose();
      setState(() {
        _point = point;
        _draft = draft;
        _original = _snapshot(draft);
        _nearby = nearby;
        _fieldErrors = const {};
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  /// Só os campos alterados pelo administrador.
  Map<String, dynamic> _corrections() {
    final draft = _draft!;
    final payload = draft.toPayload();
    return {
      for (final e in payload.entries)
        if (_original[e.key] != jsonEncode(e.value)) e.key: e.value,
    };
  }

  bool _sectionChanged(String section) {
    final changed = _corrections().keys.toSet();
    return _sectionKeys[section]!.any(changed.contains);
  }

  Future<void> _updateAddressFromPin() async {
    final p = _draft?.position;
    if (p == null) return;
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

  Future<void> _afterOutcome(ReviewOutcome outcome) async {
    ref.invalidate(adminDashboardProvider);
    if (!mounted) return;
    showMessage(context, outcome.message);
    if (outcome.nextUuid == null) {
      context.pop();
      return;
    }
    final go = await confirmAction(
      context,
      title: 'Próxima sugestão',
      message:
          '${outcome.nextName ?? ''}\nEnviada ${Dates.relative(outcome.nextCreatedAt)}.',
      confirmLabel: 'Avaliar',
      cancelLabel: 'Voltar à lista',
    );
    if (!mounted) return;
    if (go) {
      context.pushReplacement('${Routes.admin}/approvals/${outcome.nextUuid}');
    } else {
      context.pop();
    }
  }

  Future<void> _handleError(ApiException e) async {
    if (e.isConflict) {
      await confirmAction(
        context,
        title: 'Sugestão já avaliada',
        message: e.userMessage,
        confirmLabel: 'Entendi',
      );
      if (mounted) _load();
      return;
    }
    if (e.isValidation) {
      setState(
        () => _fieldErrors = {
          for (final k in e.fieldErrors.keys) k: e.fieldError(k),
        },
      );
    }
    showError(context, e);
  }

  Future<void> _approve() async {
    final error = _draft!.scheduleError();
    if (error != null) {
      showMessage(context, error);
      return;
    }
    if (_draft!.categories.isEmpty) {
      showMessage(context, 'Escolha ao menos uma categoria.');
      return;
    }
    setState(() => _busy = true);
    try {
      final outcome = await ref
          .read(adminRepositoryProvider)
          .approve(widget.uuid, _corrections());
      await _afterOutcome(outcome);
    } on ApiException catch (e) {
      if (mounted) await _handleError(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reject({AdminPoint? duplicate}) async {
    final result = await showModalBottomSheet<_Rejection>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _RejectSheet(duplicate: duplicate, nearby: _nearby),
    );
    if (result == null || !mounted) return;
    setState(() => _busy = true);
    try {
      final outcome = await ref
          .read(adminRepositoryProvider)
          .reject(
            widget.uuid,
            reasonCode: result.reason,
            comment: result.comment,
            duplicateOf: result.duplicateOf,
          );
      await _afterOutcome(outcome);
    } on ApiException catch (e) {
      if (mounted) await _handleError(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final point = _point;
    Widget body;
    if (_error != null) {
      body = ErrorMessage(error: _error!, onRetry: _load);
    } else if (point == null) {
      body = const LoadingMessage();
    } else {
      body = LayoutBuilder(
        builder: (context, c) {
          final wide = c.maxWidth >= AppDimens.adminSplitBreakpoint;
          final map = MapFrame(child: _mapView(point));
          final form = SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            child: ContentWidth(child: _details(point)),
          );
          if (wide) {
            return Row(
              children: [
                Expanded(
                  child: Padding(padding: const EdgeInsets.all(8), child: map),
                ),
                Expanded(child: form),
              ],
            );
          }
          return Column(
            children: [
              SizedBox(
                height: c.maxHeight * 0.45,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(6, 0, 6, 0),
                  child: map,
                ),
              ),
              Expanded(child: form),
            ],
          );
        },
      );
    }

    final pending = point?.isPending ?? false;
    final corrected =
        point != null && _draft != null && _corrections().isNotEmpty;
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            const EcoHeader(
              title: 'Avaliar sugestão',
              titleStyle: AppText.sectionTitle,
              leading: BackCircle(),
            ),
            Expanded(child: body),
            if (pending)
              Container(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                decoration: const BoxDecoration(
                  color: AppColors.card,
                  border: Border(
                    top: BorderSide(color: AppColors.textPrimary, width: 1.5),
                  ),
                ),
                child: ContentWidth(
                  child: Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: PillButton(
                          label: 'Recusar',
                          variant: PillVariant.dangerOutline,
                          onPressed: _busy ? null : () => _reject(),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 3,
                        child: PillButton(
                          label: corrected
                              ? 'Aprovar com correções'
                              : 'Aprovar',
                          loading: _busy,
                          onPressed: _approve,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _mapView(AdminPoint point) {
    final draft = _draft!;
    return EcoMapView(
      EcoMapProps(
        initialCenter: point.position,
        initialZoom: 17,
        controller: _map,
        pin: draft.position,
        pinDraggable: point.isPending,
        markers: [
          for (final n in _nearby)
            MapMarker(
              id: n.uuid,
              position: n.position,
              color: AppColors.markerMuted,
              title: n.name,
            ),
        ],
        onPinMoved: (p) => setState(() => draft.position = p),
        onMarkerTap: (id) {
          final n = _nearby.where((x) => x.uuid == id).firstOrNull;
          if (n != null) showMessage(context, n.name);
        },
      ),
    );
  }

  Widget _details(AdminPoint point) {
    final draft = _draft!;
    final editable = point.isPending;
    final categories = ref.watch(wasteCategoriesProvider).value ?? const [];
    final submitter = point.submitter;

    Widget tag(String section) => _sectionChanged(section)
        ? const TagChip(
            label: 'Corrigido',
            icon: PhosphorIconsRegular.pencilSimple,
          )
        : const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text(point.name, style: AppText.sectionTitle)),
            TagChip(
              label: point.statusLabel,
              icon: pointStatusIcon(point.status),
              color: pointStatusColor(point.status),
            ),
          ],
        ),
        if (point.possibleDuplicate) ...[
          const SizedBox(height: 8),
          const NoticeBox(
            icon: PhosphorIconsRegular.copy,
            color: AppColors.close,
            text: 'Possível duplicado: há um ponto parecido por perto. Confira "Pontos próximos".',
          ),
        ],
        if (!editable) ...[
          const SizedBox(height: 8),
          const NoticeBox(
            icon: PhosphorIconsRegular.info,
            text: 'Esta sugestão já foi avaliada.',
          ),
        ],
        if (_nearby.isNotEmpty) ...[
          const SectionTitle('Pontos próximos', top: 16),
          for (final n in _nearby)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  const Icon(
                    PhosphorIconsFill.mapPin,
                    color: AppColors.markerMuted,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(n.name, style: AppText.label),
                        Text(
                          [
                            if (n.distanceM != null) '${n.distanceM} m',
                            n.statusLabel,
                            n.address.short,
                          ].where((e) => e.isNotEmpty).join(' · '),
                          style: AppText.small,
                        ),
                      ],
                    ),
                  ),
                  if (editable)
                    PillButton(
                      label: 'É este',
                      compact: true,
                      uppercase: false,
                      variant: PillVariant.outline,
                      onPressed: _busy ? null : () => _reject(duplicate: n),
                    ),
                ],
              ),
            ),
        ],
        const SizedBox(height: 16),
        IgnorePointer(
          ignoring: !editable,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FormSection(
                title: 'Localização',
                badge: tag('location'),
                children: [
                  if (editable)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 8),
                      child: Text(
                        'Arraste o marcador no mapa para corrigir a posição.',
                        style: AppText.muted,
                      ),
                    ),
                  if (editable)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: PillButton(
                        label: 'Atualizar endereço pelo mapa',
                        compact: true,
                        uppercase: false,
                        variant: PillVariant.outline,
                        icon: PhosphorIconsRegular.mapPinLine,
                        loading: _geocoding,
                        onPressed: _updateAddressFromPin,
                      ),
                    ),
                  const SizedBox(height: 10),
                  AddressFields(draft: draft, errors: _fieldErrors),
                ],
              ),
              FormSection(
                title: 'Dados do local',
                badge: tag('data'),
                children: [
                  PillField(
                    label: 'Nome:',
                    controller: draft.name,
                    errorText: _fieldErrors['name'],
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 10),
                  PointTypeField(
                    value: draft.pointType,
                    onChanged: (v) => setState(() => draft.pointType = v),
                  ),
                  const SizedBox(height: 10),
                  PillField(
                    label: 'Descrição (opcional):',
                    controller: draft.description,
                    maxLines: 4,
                    minLines: 2,
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 10),
                  PillField(
                    label: 'Telefone (opcional):',
                    controller: draft.phone,
                    keyboardType: TextInputType.phone,
                    errorText: _fieldErrors['phone'],
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 10),
                  PillField(
                    label: 'E-mail (opcional):',
                    controller: draft.email,
                    keyboardType: TextInputType.emailAddress,
                    errorText: _fieldErrors['email'],
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 10),
                  PillField(
                    label: 'Site (opcional):',
                    controller: draft.website,
                    keyboardType: TextInputType.url,
                    errorText: _fieldErrors['website'],
                    onChanged: (_) => setState(() {}),
                  ),
                ],
              ),
              FormSection(
                title: 'Categorias aceitas',
                badge: tag('categories'),
                children: [
                  CategoryMultiSelect(
                    categories: categories,
                    draft: draft,
                    errorText: _fieldErrors['categories'],
                    onChanged: () => setState(() {}),
                  ),
                ],
              ),
              FormSection(
                title: 'Horários',
                badge: tag('schedules'),
                initiallyExpanded: false,
                children: [
                  ScheduleEditor(
                    draft: draft,
                    errorText: _fieldErrors['schedules'],
                    onChanged: () => setState(() {}),
                  ),
                ],
              ),
            ],
          ),
        ),
        if (submitter != null) ...[
          const SectionTitle('Quem sugeriu', top: 8),
          Text(submitter.name, style: AppText.label),
          Text(submitter.emailMasked, style: AppText.muted),
          if (submitter.memberSince != null)
            Text(
              'Cadastrado desde ${Dates.date(submitter.memberSince)}',
              style: AppText.small,
            ),
          if (submitter.total != null)
            Text(
              '${submitter.total} sugestões · ${submitter.approved} aprovadas · ${submitter.rejected} recusadas',
              style: AppText.small,
            ),
          if (point.createdAt != null)
            Text(
              'Enviada em ${Dates.dateTime(point.createdAt)}',
              style: AppText.small,
            ),
        ],
        if (point.reviews.isNotEmpty) ...[
          const SectionTitle('Histórico'),
          for (final r in point.reviews)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${AdminLabels.pointStatus[r.newStatus] ?? r.newStatus}'
                    '${r.reviewer == null ? '' : ' por ${r.reviewer}'}',
                    style: AppText.label,
                  ),
                  if (r.createdAt != null)
                    Text(Dates.dateTime(r.createdAt), style: AppText.small),
                  if ((r.reason ?? '').isNotEmpty)
                    Text('Motivo: ${r.reason}', style: AppText.bodyText),
                  if ((r.comment ?? '').isNotEmpty)
                    Text(r.comment!, style: AppText.bodyText),
                  if ((r.duplicateName ?? '').isNotEmpty)
                    Text(
                      'Duplicado de: ${r.duplicateName}',
                      style: AppText.bodyText,
                    ),
                ],
              ),
            ),
        ],
      ],
    );
  }
}

class _Rejection {
  const _Rejection(this.reason, this.comment, this.duplicateOf);

  final String reason;
  final String comment;
  final String? duplicateOf;
}

class _RejectSheet extends StatefulWidget {
  const _RejectSheet({this.duplicate, required this.nearby});

  final AdminPoint? duplicate;
  final List<AdminPoint> nearby;

  @override
  State<_RejectSheet> createState() => _RejectSheetState();
}

class _RejectSheetState extends State<_RejectSheet> {
  late String _reason = widget.duplicate != null ? 'duplicate' : 'not_found';
  late String? _duplicateOf = widget.duplicate?.uuid;
  late final _comment = TextEditingController(
    text: AdminLabels.rejectionDefaults[_reason],
  );
  String? _error;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  void _setReason(String r) {
    final previousDefault = AdminLabels.rejectionDefaults[_reason];
    setState(() {
      _reason = r;
      if (_comment.text.trim().isEmpty || _comment.text == previousDefault) {
        _comment.text = AdminLabels.rejectionDefaults[r] ?? '';
      }
    });
  }

  void _submit() {
    if (_comment.text.trim().length < 5) {
      setState(
        () => _error = 'Explique o motivo ao cidadão (mín. 5 caracteres).',
      );
      return;
    }
    if (_reason == 'duplicate' && _duplicateOf == null) {
      setState(() => _error = 'Escolha qual ponto já existe.');
      return;
    }
    Navigator.of(context).pop(
      _Rejection(
        _reason,
        _comment.text.trim(),
        _reason == 'duplicate' ? _duplicateOf : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        24,
        0,
        24,
        24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: ContentWidth(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Recusar sugestão', style: AppText.listTitle),
              const SizedBox(height: 8),
              RadioGroup<String>(
                groupValue: _reason,
                onChanged: (v) {
                  if (v != null) _setReason(v);
                },
                child: Column(
                  children: [
                    for (final e in AdminLabels.rejectionReasons.entries)
                      RadioListTile<String>(
                        value: e.key,
                        contentPadding: EdgeInsets.zero,
                        title: Text(e.value, style: AppText.bodyText),
                      ),
                  ],
                ),
              ),
              if (_reason == 'duplicate') ...[
                const Text('Ponto que já existe:', style: AppText.label),
                const SizedBox(height: 6),
                if (widget.nearby.isEmpty)
                  const Text(
                    'Nenhum ponto próximo encontrado.',
                    style: AppText.muted,
                  )
                else
                  DropdownButtonFormField<String>(
                    initialValue: _duplicateOf,
                    isExpanded: true,
                    items: [
                      for (final n in widget.nearby)
                        DropdownMenuItem(
                          value: n.uuid,
                          child: Text(
                            n.distanceM == null
                                ? n.name
                                : '${n.name} (${n.distanceM} m)',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (v) => setState(() => _duplicateOf = v),
                  ),
                const SizedBox(height: 12),
              ],
              PillField(
                label: 'Explicação para o cidadão:',
                controller: _comment,
                minLines: 3,
                maxLines: 6,
                maxLength: 1000,
                errorText: _error,
              ),
              const SizedBox(height: 16),
              PillButton(
                label: 'Recusar',
                variant: PillVariant.danger,
                onPressed: _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
