import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/eco_icons.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/theme/palette.dart';
import '../../../core/widgets/category_circle.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/layout.dart';
import '../../../core/widgets/pill_button.dart';
import '../../../core/widgets/pill_field.dart';
import '../../../core/widgets/states.dart';
import '../../map/data/map_repository.dart';
import '../../map/domain/models.dart';
import '../data/admin_repository.dart';
import '../domain/admin_models.dart';
import 'admin_common.dart';

final _adminWasteCategoriesProvider =
    FutureProvider.autoDispose<List<WasteCategory>>(
      (ref) => ref.watch(adminRepositoryProvider).wasteCategories(),
    );

/// Categorias de resíduos: lista na ordem de exibição, reordenável.
class WasteCategoriesScreen extends ConsumerStatefulWidget {
  const WasteCategoriesScreen({super.key});

  @override
  ConsumerState<WasteCategoriesScreen> createState() =>
      _WasteCategoriesScreenState();
}

class _WasteCategoriesScreenState extends ConsumerState<WasteCategoriesScreen> {
  List<WasteCategory>? _order;
  bool _savingOrder = false;

  void _changed() {
    ref.invalidate(_adminWasteCategoriesProvider);
    ref.invalidate(wasteCategoriesProvider);
    setState(() => _order = null);
  }

  Future<void> _edit(WasteCategory? c) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => WasteCategoryEditor(category: c)),
    );
    if (saved == true) _changed();
  }

  Future<void> _reorder(List<WasteCategory> list, int from, int to) async {
    final items = [...list];
    if (to > from) to -= 1;
    items.insert(to, items.removeAt(from));
    setState(() {
      _order = items;
      _savingOrder = true;
    });
    try {
      await ref.read(adminRepositoryProvider).reorderWasteCategories([
        for (final c in items) c.uuid,
      ]);
      ref.invalidate(wasteCategoriesProvider);
      if (mounted) showMessage(context, 'Ordem salva.');
    } on ApiException catch (e) {
      if (mounted) {
        showError(context, e);
        _changed();
      }
    } finally {
      if (mounted) setState(() => _savingOrder = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(_adminWasteCategoriesProvider);
    return PermissionGate(
      permission: 'waste_categories.manage',
      title: 'Categorias de resíduos',
      child: EcoPage(
        title: 'Categorias de resíduos',
        titleStyle: AppText.sectionTitle,
        trailing: NewButton(onPressed: () => _edit(null)),
        children: [
          async.when(
            loading: () => const LoadingMessage(),
            error: (e, _) => ErrorMessage(
              error: e,
              onRetry: () => ref.invalidate(_adminWasteCategoriesProvider),
            ),
            data: (data) {
              final list = _order ?? data;
              if (list.isEmpty) {
                return const StateMessage(
                  icon: PhosphorIconsRegular.recycle,
                  message: 'Nenhuma categoria cadastrada.',
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    _savingOrder
                        ? 'Salvando a ordem…'
                        : 'Arraste pela alça para mudar a ordem de exibição.',
                    style: context.mutedText,
                  ),
                  const SizedBox(height: 8),
                  ReorderableListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    buildDefaultDragHandles: false,
                    itemCount: list.length,
                    onReorder: (a, b) => _reorder(list, a, b),
                    itemBuilder: (context, i) {
                      final c = list[i];
                      return Material(
                        key: ValueKey(c.uuid),
                        color: context.eco.bg,
                        child: Column(
                          children: [
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              minTileHeight: 64,
                              leading: CategoryCircle(
                                color: c.color,
                                iconKey: c.iconKey,
                                size: 44,
                              ),
                              title: Text(c.name, style: AppText.listTitle),
                              subtitle: Text(
                                [
                                  if (!c.isActive) 'Inativa',
                                  'Periculosidade: ${AdminLabels.hazardLevels[c.hazardLevel] ?? c.hazardLevel}',
                                  if (c.pointsCount != null)
                                    '${c.pointsCount} pontos',
                                ].join(' · '),
                                style: AppText.small,
                              ),
                              onTap: () => _edit(c),
                              trailing: ReorderableDragStartListener(
                                index: i,
                                child: const Padding(
                                  padding: EdgeInsets.all(8),
                                  child: Icon(
                                    PhosphorIconsRegular.dotsSixVertical,
                                    semanticLabel: 'Mover',
                                  ),
                                ),
                              ),
                            ),
                            const ThinDivider(),
                          ],
                        ),
                      );
                    },
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Cadastro/edição de categoria de resíduo, com prévia da cor.
class WasteCategoryEditor extends ConsumerStatefulWidget {
  const WasteCategoryEditor({super.key, this.category});

  final WasteCategory? category;

  @override
  ConsumerState<WasteCategoryEditor> createState() =>
      _WasteCategoryEditorState();
}

class _WasteCategoryEditorState extends ConsumerState<WasteCategoryEditor> {
  late final WasteCategory? c = widget.category;
  late final _name = TextEditingController(text: c?.name ?? '');
  late final _description = TextEditingController(text: c?.description ?? '');
  late final _guidance = TextEditingController(text: c?.disposalGuidance ?? '');
  late final _risks = TextEditingController(text: c?.healthRiskNotes ?? '');
  late final _color = TextEditingController(text: c?.colorHex ?? '');
  late String _icon = c?.iconKey ?? 'other';
  late String _hazard = c?.hazardLevel ?? 'low';
  late bool _active = c?.isActive ?? true;
  bool _saving = false;
  Map<String, String?> _errors = const {};

  @override
  void dispose() {
    for (final t in [_name, _description, _guidance, _risks, _color]) {
      t.dispose();
    }
    super.dispose();
  }

  bool get _validColor =>
      RegExp(r'^#[0-9A-Fa-f]{6}$').hasMatch(_color.text.trim());

  String? _opt(TextEditingController t) =>
      t.text.trim().isEmpty ? null : t.text.trim();

  Future<void> _save() async {
    final errors = <String, String?>{
      if (_name.text.trim().length < 2) 'name': 'Informe o nome.',
      if (!_validColor) 'color_hex': 'Use o formato #RRGGBB.',
    };
    setState(() => _errors = errors);
    if (errors.isNotEmpty) return;
    setState(() => _saving = true);
    try {
      await ref.read(adminRepositoryProvider).saveWasteCategory(c?.uuid, {
        'name': _name.text.trim(),
        'description': _opt(_description),
        'disposal_guidance': _opt(_guidance),
        'health_risk_notes': _opt(_risks),
        'hazard_level': _hazard,
        'color_hex': _color.text.trim().toUpperCase(),
        'icon_key': _icon,
        'is_active': _active,
      });
      if (!mounted) return;
      showMessage(
        context,
        c == null ? 'Categoria criada.' : 'Categoria salva.',
      );
      Navigator.of(context).pop(true);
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

  Future<void> _delete() async {
    final ok = await confirmAction(
      context,
      title: 'Excluir categoria?',
      message:
          'A categoria "${c!.name}" será removida. Categorias com pontos vinculados não podem ser excluídas; desative-as.',
      confirmLabel: 'Excluir',
      destructive: true,
    );
    if (!ok || !mounted) return;
    try {
      await ref.read(adminRepositoryProvider).deleteWasteCategory(c!.uuid);
      if (!mounted) return;
      showMessage(context, 'Categoria excluída.');
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final preview = _validColor
        ? AppColors.fromHex(_color.text.trim())
        : AppColors.markerMuted;
    return EcoPage(
      title: c == null ? 'Nova categoria' : 'Editar categoria',
      titleStyle: AppText.sectionTitle,
      bottom: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
        child: PillButton(label: 'Salvar', loading: _saving, onPressed: _save),
      ),
      children: [
        Center(
          child: Column(
            children: [
              CategoryCircle(color: preview, iconKey: _icon, size: 84),
              const SizedBox(height: 6),
              Text(
                _name.text.isEmpty ? 'Prévia' : _name.text,
                style: AppText.categoryName,
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        PillField(
          label: 'Nome:',
          controller: _name,
          errorText: _errors['name'],
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 10),
        PillField(
          label: 'Cor (#RRGGBB):',
          controller: _color,
          hint: '#005909',
          maxLength: 7,
          errorText: _errors['color_hex'],
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp('[#0-9A-Fa-f]')),
          ],
          onChanged: (_) => setState(() {}),
        ),
        const SectionTitle('Ícone'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final k in CategoryIcons.keys)
              Tooltip(
                message: CategoryIcons.labels[k] ?? k,
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () => setState(() => _icon = k),
                  child: CategoryCircle(
                    color: preview,
                    iconKey: k,
                    size: 48,
                    selected: _icon == k,
                    semanticLabel: CategoryIcons.labels[k] ?? k,
                  ),
                ),
              ),
          ],
        ),
        if (_errors['icon_key'] != null)
          Text(_errors['icon_key']!, style: context.errorText),
        const SizedBox(height: 16),
        const Text('Periculosidade:', style: AppText.label),
        const SizedBox(height: 6),
        DropdownButtonFormField<String>(
          initialValue: _hazard,
          isExpanded: true,
          items: [
            for (final e in AdminLabels.hazardLevels.entries)
              DropdownMenuItem(value: e.key, child: Text(e.value)),
          ],
          onChanged: (v) => setState(() => _hazard = v ?? _hazard),
        ),
        const SizedBox(height: 10),
        PillField(
          label: 'Descrição (opcional):',
          controller: _description,
          minLines: 2,
          maxLines: 4,
          maxLength: 2000,
          errorText: _errors['description'],
        ),
        const SizedBox(height: 10),
        PillField(
          label: 'Como descartar (opcional):',
          controller: _guidance,
          minLines: 3,
          maxLines: 8,
          maxLength: 5000,
          errorText: _errors['disposal_guidance'],
        ),
        const SizedBox(height: 10),
        PillField(
          label: 'Riscos à saúde (opcional):',
          controller: _risks,
          minLines: 2,
          maxLines: 6,
          maxLength: 5000,
          errorText: _errors['health_risk_notes'],
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: _active,
          title: const Text('Ativa (aparece no app)', style: AppText.label),
          onChanged: (v) => setState(() => _active = v),
        ),
        if (c != null) ...[
          const SizedBox(height: 8),
          PillButton(
            label: 'Excluir categoria',
            variant: PillVariant.dangerOutline,
            uppercase: false,
            onPressed: _delete,
          ),
        ],
      ],
    );
  }
}
