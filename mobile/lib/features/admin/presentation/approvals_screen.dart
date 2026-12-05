import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/eco_icons.dart';

import '../../../app/routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/utils/dates.dart';
import '../../../core/widgets/category_circle.dart';
import '../../../core/widgets/layout.dart';
import '../../../core/widgets/pill_button.dart';
import '../../../core/widgets/pill_field.dart';
import '../../map/data/map_repository.dart';
import '../../map/domain/models.dart';
import '../data/admin_repository.dart';
import '../domain/admin_models.dart';
import 'admin_common.dart';

/// Filtros da lista de aprovações.
class ApprovalFilters {
  const ApprovalFilters({
    this.city,
    this.category,
    this.pointType,
    this.possibleDuplicate = false,
    this.from,
    this.to,
  });

  final String? city;
  final String? category;
  final String? pointType;
  final bool possibleDuplicate;
  final DateTime? from;
  final DateTime? to;

  bool get active =>
      (city ?? '').isNotEmpty ||
      category != null ||
      pointType != null ||
      possibleDuplicate ||
      from != null ||
      to != null;

  String _d(DateTime? d) => d == null
      ? ''
      : '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  String? get fromParam => from == null ? null : _d(from);
  String? get toParam => to == null ? null : _d(to);

  @override
  String toString() =>
      '$city|$category|$pointType|$possibleDuplicate|${_d(from)}|${_d(to)}';
}

/// Seção 8.3: Pendentes / Aprovadas / Recusadas.
class ApprovalsScreen extends ConsumerStatefulWidget {
  const ApprovalsScreen({super.key});

  @override
  ConsumerState<ApprovalsScreen> createState() => _ApprovalsScreenState();
}

class _ApprovalsScreenState extends ConsumerState<ApprovalsScreen> {
  int _tab = 0;
  ApprovalFilters _filters = const ApprovalFilters();
  int _refresh = 0;

  static const _tabs = [
    ('Pendentes', 'pending'),
    ('Aprovadas', 'active'),
    ('Recusadas', 'rejected'),
  ];

  Future<void> _openFilters() async {
    final result = await showModalBottomSheet<ApprovalFilters>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _FilterSheet(initial: _filters),
    );
    if (result != null) setState(() => _filters = result);
  }

  Future<void> _open(AdminPoint p) async {
    await context.push('${Routes.admin}/approvals/${p.uuid}');
    if (mounted) {
      setState(() => _refresh++);
      ref.invalidate(adminDashboardProvider);
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = _tabs[_tab].$2;
    return PermissionGate(
      permission: 'collection_points.review',
      title: 'Aprovações',
      child: EcoPage(
        title: 'Aprovações',
        trailing: FilterButton(
          onPressed: _openFilters,
          active: _filters.active,
        ),
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var i = 0; i < _tabs.length; i++)
                ChoicePill(
                  label: _tabs[i].$1,
                  selected: _tab == i,
                  onTap: () => setState(() => _tab = i),
                ),
            ],
          ),
          const SizedBox(height: 16),
          PagedList<AdminPoint>(
            resetKey: '$status|$_filters|$_refresh',
            emptyIcon: PhosphorIconsRegular.sealCheck,
            emptyMessage: switch (status) {
              'pending' => 'Nenhuma sugestão aguardando aprovação.',
              'active' => 'Nenhuma sugestão aprovada.',
              _ => 'Nenhuma sugestão recusada.',
            },
            load: (page) => ref
                .read(adminRepositoryProvider)
                .points(
                  status: status,
                  suggestionsOnly: true,
                  city: _filters.city,
                  category: _filters.category,
                  pointType: _filters.pointType,
                  possibleDuplicate: _filters.possibleDuplicate,
                  from: _filters.fromParam,
                  to: _filters.toParam,
                  page: page,
                ),
            itemBuilder: (context, p, _) =>
                _ApprovalRow(point: p, onTap: () => _open(p)),
          ),
        ],
      ),
    );
  }
}

class _ApprovalRow extends StatelessWidget {
  const _ApprovalRow({required this.point, required this.onTap});

  final AdminPoint point;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(point.name, style: AppText.listTitle),
                  const SizedBox(height: 2),
                  Text(
                    [
                      point.pointTypeLabel,
                      point.address.short,
                    ].where((e) => e.isNotEmpty).join(' · '),
                    style: AppText.muted,
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 4,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      for (final c in point.categories.take(6))
                        CategoryCircle(
                          color: c.color,
                          iconKey: c.iconKey,
                          size: 24,
                          semanticLabel: c.name,
                        ),
                      if (point.possibleDuplicate)
                        const TagChip(
                          label: 'Possível duplicado',
                          icon: PhosphorIconsRegular.copy,
                          color: AppColors.close,
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    [
                      if (point.submitter != null)
                        'por ${point.submitter!.name}',
                      if (point.createdAt != null)
                        Dates.relative(point.createdAt),
                    ].join(' · '),
                    style: AppText.small,
                  ),
                ],
              ),
            ),
            const Icon(
              PhosphorIconsRegular.caretRight,
              color: AppColors.textPrimary,
            ),
          ],
        ),
      ),
    );
  }
}

class _FilterSheet extends ConsumerStatefulWidget {
  const _FilterSheet({required this.initial});

  final ApprovalFilters initial;

  @override
  ConsumerState<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends ConsumerState<_FilterSheet> {
  late final _city = TextEditingController(text: widget.initial.city ?? '');
  late String? _category = widget.initial.category;
  late String? _type = widget.initial.pointType;
  late bool _dup = widget.initial.possibleDuplicate;
  late DateTime? _from = widget.initial.from;
  late DateTime? _to = widget.initial.to;

  @override
  void dispose() {
    _city.dispose();
    super.dispose();
  }

  Future<void> _pickDate(bool from) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      firstDate: DateTime(now.year - 5),
      lastDate: now,
      initialDate: (from ? _from : _to) ?? now,
    );
    if (picked != null) setState(() => from ? _from = picked : _to = picked);
  }

  @override
  Widget build(BuildContext context) {
    final categories = ref.watch(wasteCategoriesProvider).value ?? const [];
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
              const Text('Filtros', style: AppText.listTitle),
              const SizedBox(height: 12),
              PillField(label: 'Cidade:', controller: _city),
              const SizedBox(height: 12),
              const Text('Categoria:', style: AppText.label),
              const SizedBox(height: 6),
              DropdownButtonFormField<String?>(
                initialValue: _category,
                isExpanded: true,
                items: [
                  const DropdownMenuItem(value: null, child: Text('Todas')),
                  for (final c in categories)
                    DropdownMenuItem(value: c.uuid, child: Text(c.name)),
                ],
                onChanged: (v) => setState(() => _category = v),
              ),
              const SizedBox(height: 12),
              const Text('Tipo de local:', style: AppText.label),
              const SizedBox(height: 6),
              DropdownButtonFormField<String?>(
                initialValue: _type,
                isExpanded: true,
                items: [
                  const DropdownMenuItem(value: null, child: Text('Todos')),
                  for (final e in PointTypes.labels.entries)
                    DropdownMenuItem(value: e.key, child: Text(e.value)),
                ],
                onChanged: (v) => setState(() => _type = v),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: PillButton(
                      label: _from == null ? 'De' : 'De ${Dates.date(_from)}',
                      compact: true,
                      uppercase: false,
                      variant: PillVariant.outline,
                      icon: PhosphorIconsRegular.calendar,
                      onPressed: () => _pickDate(true),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: PillButton(
                      label: _to == null ? 'Até' : 'Até ${Dates.date(_to)}',
                      compact: true,
                      uppercase: false,
                      variant: PillVariant.outline,
                      icon: PhosphorIconsRegular.calendar,
                      onPressed: () => _pickDate(false),
                    ),
                  ),
                ],
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _dup,
                title: const Text(
                  'Só possíveis duplicados',
                  style: AppText.label,
                ),
                onChanged: (v) => setState(() => _dup = v),
              ),
              const SizedBox(height: 8),
              PillButton(
                label: 'Aplicar',
                onPressed: () => Navigator.of(context).pop(
                  ApprovalFilters(
                    city: _city.text.trim().isEmpty ? null : _city.text.trim(),
                    category: _category,
                    pointType: _type,
                    possibleDuplicate: _dup,
                    from: _from,
                    to: _to,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () =>
                    Navigator.of(context).pop(const ApprovalFilters()),
                child: const Text('Limpar filtros'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
