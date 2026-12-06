import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/eco_icons.dart';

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
import '../../profile/presentation/password_confirm.dart';
import '../data/admin_repository.dart';
import '../domain/admin_models.dart';
import 'admin_common.dart';

// ---------------------------------------------------------------------------
// Histórico de atividades
// ---------------------------------------------------------------------------

class ActivityLogScreen extends ConsumerStatefulWidget {
  const ActivityLogScreen({super.key});

  @override
  ConsumerState<ActivityLogScreen> createState() => _ActivityLogScreenState();
}

class _ActivityLogScreenState extends ConsumerState<ActivityLogScreen> {
  String? _action;
  DateTime? _from;
  DateTime? _to;

  String? _d(DateTime? d) => d == null
      ? null
      : '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> _filters() async {
    final action = TextEditingController(text: _action ?? '');
    DateTime? from = _from;
    DateTime? to = _to;
    final apply = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheet) {
          Future<void> pick(bool isFrom) async {
            final now = DateTime.now();
            final d = await showDatePicker(
              context: context,
              firstDate: DateTime(now.year - 10),
              lastDate: now,
              initialDate: (isFrom ? from : to) ?? now,
            );
            if (d != null) setSheet(() => isFrom ? from = d : to = d);
          }

          return Padding(
            padding: EdgeInsets.fromLTRB(
              24,
              0,
              24,
              24 + MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: ContentWidth(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('Filtros', style: AppText.listTitle),
                  const SizedBox(height: 12),
                  PillField(
                    label: 'Ação (começa com):',
                    hint: 'ex.: collection_point',
                    controller: action,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: PillButton(
                          label: from == null ? 'De' : 'De ${Dates.date(from)}',
                          compact: true,
                          uppercase: false,
                          variant: PillVariant.outline,
                          onPressed: () => pick(true),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: PillButton(
                          label: to == null ? 'Até' : 'Até ${Dates.date(to)}',
                          compact: true,
                          uppercase: false,
                          variant: PillVariant.outline,
                          onPressed: () => pick(false),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  PillButton(
                    label: 'Aplicar',
                    onPressed: () => Navigator.of(context).pop(true),
                  ),
                  TextButton(
                    onPressed: () {
                      action.clear();
                      from = null;
                      to = null;
                      Navigator.of(context).pop(true);
                    },
                    child: const Text('Limpar filtros'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (apply == true && mounted) {
      setState(() {
        _action = action.text.trim().isEmpty ? null : action.text.trim();
        _from = from;
        _to = to;
      });
    }
    action.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _action != null || _from != null || _to != null;
    return PermissionGate(
      permission: 'activity_logs.view',
      title: 'Histórico',
      child: EcoPage(
        title: 'Histórico de atividades',
        titleStyle: AppText.sectionTitle,
        trailing: FilterButton(onPressed: _filters, active: filtered),
        children: [
          PagedList<ActivityLog>(
            resetKey: '$_action|${_d(_from)}|${_d(_to)}',
            emptyIcon: PhosphorIconsRegular.clockCounterClockwise,
            emptyMessage: 'Nenhuma atividade registrada.',
            load: (page) => ref
                .read(adminRepositoryProvider)
                .activityLogs(
                  action: _action,
                  from: _d(_from),
                  to: _d(_to),
                  page: page,
                ),
            itemBuilder: (context, log, _) => _LogTile(log),
          ),
        ],
      ),
    );
  }
}

class _LogTile extends StatelessWidget {
  const _LogTile(this.log);

  final ActivityLog log;

  List<Widget> _changes(BuildContext context) {
    final c = log.changes;
    if (c == null) return const [];
    if (c is Map && c.isNotEmpty) {
      return [
        for (final e in c.entries)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child:
                e.value is Map &&
                    ((e.value as Map).containsKey('old') ||
                        (e.value as Map).containsKey('new'))
                ? Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(text: '${e.key}: ', style: AppText.label),
                        TextSpan(
                          text: _fmt((e.value as Map)['old']),
                          style: AppText.small.copyWith(
                            color: context.eco.danger,
                            decoration: TextDecoration.lineThrough,
                          ),
                        ),
                        const TextSpan(text: '  →  ', style: AppText.small),
                        TextSpan(
                          text: _fmt((e.value as Map)['new']),
                          style: AppText.small.copyWith(
                            color: context.eco.primary,
                          ),
                        ),
                      ],
                    ),
                  )
                : Text('${e.key}: ${_fmt(e.value)}', style: AppText.small),
          ),
      ];
    }
    return [Text(_fmt(c), style: AppText.small)];
  }

  static String _fmt(Object? v) {
    if (v == null) return '(vazio)';
    if (v is String) return v.isEmpty ? '(vazio)' : v;
    final s = jsonEncode(v);
    return s.length > 300 ? '${s.substring(0, 300)}…' : s;
  }

  @override
  Widget build(BuildContext context) {
    final changes = _changes(context);
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(bottom: 12),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        title: Text(log.action, style: AppText.label),
        subtitle: Text(
          [
            log.actorName ?? 'Sistema',
            if (log.entityType != null) log.entityType!,
            Dates.dateTime(log.createdAt),
          ].join(' · '),
          style: AppText.small,
        ),
        children: [
          if (log.actorEmail != null)
            Text('Por: ${log.actorEmail}', style: AppText.small),
          if (log.ipAddress != null)
            Text('IP: ${log.ipAddress}', style: AppText.small),
          if (log.userAgent != null)
            Text('Aparelho: ${log.userAgent}', style: AppText.small),
          if (changes.isEmpty)
            Text('Sem detalhes.', style: context.mutedText)
          else
            ...changes,
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Configurações
// ---------------------------------------------------------------------------

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  List<SettingItem>? _items;
  final Map<String, TextEditingController> _ints = {};
  final Map<String, (TextEditingController, TextEditingController)> _legal = {};
  Object? _error;
  bool _saving = false;
  Map<String, String?> _errors = const {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _disposeControllers();
    super.dispose();
  }

  void _disposeControllers() {
    for (final c in _ints.values) {
      c.dispose();
    }
    for (final (a, b) in _legal.values) {
      a.dispose();
      b.dispose();
    }
    _ints.clear();
    _legal.clear();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final items = await ref.read(adminRepositoryProvider).settings();
      if (!mounted) return;
      _disposeControllers();
      for (final s in items) {
        if (s.type == 'legal') {
          final v = s.value is Map ? s.value as Map : const {};
          _legal[s.key] = (
            TextEditingController(text: '${v['version'] ?? ''}'),
            TextEditingController(text: '${v['body'] ?? ''}'),
          );
        } else {
          _ints[s.key] = TextEditingController(text: '${s.value ?? ''}');
        }
      }
      setState(() => _items = items);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Map<String, dynamic> _changed() {
    final out = <String, dynamic>{};
    for (final s in _items ?? const <SettingItem>[]) {
      if (s.type == 'legal') {
        final (version, body) = _legal[s.key]!;
        final v = s.value is Map ? s.value as Map : const {};
        if (version.text.trim() != '${v['version'] ?? ''}' ||
            body.text != '${v['body'] ?? ''}') {
          out[s.key] = {'version': version.text.trim(), 'body': body.text};
        }
      } else {
        final n = int.tryParse(_ints[s.key]!.text.trim());
        if (n != null && '$n' != '${s.value}') out[s.key] = n;
      }
    }
    return out;
  }

  Future<void> _save() async {
    final errors = <String, String?>{};
    for (final s in _items!) {
      if (s.type == 'legal') {
        if (_legal[s.key]!.$1.text.trim().isEmpty) {
          errors[s.key] = 'Informe a versão.';
        }
        continue;
      }
      final n = int.tryParse(_ints[s.key]!.text.trim());
      if (n == null ||
          (s.min != null && n < s.min!) ||
          (s.max != null && n > s.max!)) {
        errors[s.key] = 'Use um número entre ${s.min} e ${s.max}.';
      }
    }
    setState(() => _errors = errors);
    if (errors.isNotEmpty) return;
    final changed = _changed();
    if (changed.isEmpty) {
      showMessage(context, 'Nada foi alterado.');
      return;
    }
    setState(() => _saving = true);
    final message = await runSensitive(
      context,
      ref,
      () => ref.read(adminRepositoryProvider).saveSettings(changed),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (message != null) {
      showMessage(context, message);
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    final groups = <String, List<SettingItem>>{};
    for (final s in items ?? const <SettingItem>[]) {
      groups.putIfAbsent(s.group, () => []).add(s);
    }
    return PermissionGate(
      permission: 'settings.manage',
      title: 'Configurações',
      child: EcoPage(
        title: 'Configurações',
        bottom: items == null
            ? null
            : Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: PillButton(
                  label: 'Salvar',
                  loading: _saving,
                  onPressed: _save,
                ),
              ),
        children: [
          if (_error != null)
            ErrorMessage(error: _error!, onRetry: _load)
          else if (items == null)
            const LoadingMessage()
          else
            for (final g in groups.entries)
              FormSection(
                title: AdminLabels.settingGroups[g.key] ?? g.key,
                initiallyExpanded: g.key != 'legal',
                children: [
                  for (final s in g.value) ...[
                    if (s.type == 'legal') ...[
                      Text(s.label, style: AppText.listTitle),
                      const SizedBox(height: 6),
                      PillField(
                        label: 'Versão:',
                        controller: _legal[s.key]!.$1,
                        maxLength: 20,
                        errorText: _errors[s.key],
                      ),
                      const SizedBox(height: 8),
                      PillField(
                        label: 'Texto (Markdown):',
                        controller: _legal[s.key]!.$2,
                        minLines: 6,
                        maxLines: 16,
                        keyboardType: TextInputType.multiline,
                      ),
                      const Padding(
                        padding: EdgeInsets.only(top: 4, bottom: 12),
                        child: Text(
                          'Ao mudar a versão, os usuários verão o novo texto.',
                          style: AppText.small,
                        ),
                      ),
                    ] else ...[
                      PillField(
                        label: s.label,
                        controller: _ints[s.key],
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        helper: s.min == null
                            ? null
                            : Text(
                                'De ${s.min} a ${s.max}.',
                                style: AppText.small,
                              ),
                        errorText: _errors[s.key],
                      ),
                      const SizedBox(height: 12),
                    ],
                  ],
                ],
              ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Estatísticas
// ---------------------------------------------------------------------------

final _statisticsProvider = FutureProvider.autoDispose<AdminStatistics>(
  (ref) => ref.watch(adminRepositoryProvider).statistics(),
);

class StatisticsScreen extends ConsumerWidget {
  const StatisticsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(_statisticsProvider);
    return PermissionGate(
      permission: 'statistics.view',
      title: 'Estatísticas',
      child: EcoPage(
        title: 'Estatísticas',
        children: [
          async.when(
            loading: () => const LoadingMessage(),
            error: (e, _) => ErrorMessage(
              error: e,
              onRetry: () => ref.invalidate(_statisticsProvider),
            ),
            data: (s) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SectionTitle('Pontos ativos por categoria', top: 0),
                if (s.byCategory.isEmpty)
                  Text('Sem dados.', style: context.mutedText)
                else
                  for (final c in s.byCategory)
                    _Bar(
                      label: c.name,
                      value: c.activePoints,
                      max: s.byCategory
                          .map((e) => e.activePoints)
                          .fold(0, (a, b) => a > b ? a : b),
                      color: c.color,
                      leading: CategoryCircle(
                        color: c.color,
                        iconKey: c.iconKey,
                        size: 28,
                      ),
                    ),
                const SectionTitle('Pontos ativos por cidade'),
                if (s.byCity.isEmpty)
                  Text('Sem dados.', style: context.mutedText)
                else
                  for (final c in s.byCity)
                    _Bar(
                      label: c.$1,
                      value: c.$2,
                      max: s.byCity
                          .map((e) => e.$2)
                          .fold(0, (a, b) => a > b ? a : b),
                      color: context.eco.primary,
                    ),
                const SectionTitle('Sugestões nos últimos 30 dias'),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    _Number('Recebidas', s.received),
                    _Number('Aprovadas', s.approved),
                    _Number('Recusadas', s.rejected),
                  ],
                ),
                if (s.reasons.isNotEmpty) ...[
                  const SectionTitle('Motivos de recusa'),
                  for (final r in s.reasons)
                    _Bar(
                      label: r.$1,
                      value: r.$2,
                      max: s.reasons
                          .map((e) => e.$2)
                          .fold(0, (a, b) => a > b ? a : b),
                      color: context.eco.danger,
                    ),
                ],
                const SectionTitle('Conteúdos'),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    _Number('Publicados', s.contentsPublished),
                    _Number('Rascunhos', s.contentsDraft),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({
    required this.label,
    required this.value,
    required this.max,
    required this.color,
    this.leading,
  });

  final String label;
  final int value;
  final int max;
  final Color color;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final fraction = max == 0 ? 0.0 : value / max;
    return Semantics(
      label: '$label: $value',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            if (leading != null) ...[leading!, const SizedBox(width: 8)],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          label,
                          style: AppText.label,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Text('$value', style: AppText.label),
                    ],
                  ),
                  const SizedBox(height: 4),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: Stack(
                      children: [
                        Container(height: 12, color: context.eco.surface),
                        FractionallySizedBox(
                          widthFactor: fraction.clamp(0.0, 1.0),
                          child: Container(height: 12, color: color),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Number extends StatelessWidget {
  const _Number(this.label, this.value);

  final String label;
  final int value;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 140,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: context.eco.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: context.eco.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$value', style: AppText.screenTitle.copyWith(fontSize: 28)),
          Text(label, style: AppText.small),
        ],
      ),
    );
  }
}
