import 'package:flutter/material.dart';

import '../../../core/theme/eco_icons.dart';

import '../../../core/map/geo.dart';
import '../../../core/theme/palette.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/utils/dates.dart';
import '../../../core/widgets/category_circle.dart';
import '../../../core/widgets/pill_button.dart';
import '../../../core/widgets/pill_field.dart';
import '../../map/data/map_repository.dart';
import '../../map/domain/models.dart';

/// Intervalo de funcionamento editável.
class ScheduleSlot {
  ScheduleSlot(this.opensAt, this.closesAt);

  String opensAt;
  String closesAt;
}

/// Rascunho de ponto de coleta (sugestão do cidadão ou cadastro/edição
/// administrativa). Gera o corpo aceito pela API.
class PointDraft {
  PointDraft();

  GeoPoint? position;
  final name = TextEditingController();
  final description = TextEditingController();
  String pointType = 'other';
  final street = TextEditingController();
  final number = TextEditingController();
  final complement = TextEditingController();
  final neighborhood = TextEditingController();
  final city = TextEditingController();
  final state = TextEditingController();
  final postalCode = TextEditingController();
  final phone = TextEditingController();
  final email = TextEditingController();
  final website = TextEditingController();

  /// uuid da categoria → condição.
  final Map<String, TextEditingController> categories = {};
  final Map<int, List<ScheduleSlot>> schedules = {};
  bool unknownSchedule = false;

  factory PointDraft.fromPoint({
    required String name,
    String? description,
    required String pointType,
    required Address address,
    required GeoPoint position,
    String? phone,
    String? email,
    String? website,
    required List<PointCategory> categories,
    required List<Schedule> schedules,
  }) {
    final d = PointDraft()
      ..position = position
      ..pointType = pointType;
    d.name.text = name;
    d.description.text = description ?? '';
    d.street.text = address.street ?? '';
    d.number.text = address.number ?? '';
    d.complement.text = address.complement ?? '';
    d.neighborhood.text = address.neighborhood ?? '';
    d.city.text = address.city ?? '';
    d.state.text = address.state ?? '';
    d.postalCode.text = address.postalCode ?? '';
    d.phone.text = phone ?? '';
    d.email.text = email ?? '';
    d.website.text = website ?? '';
    for (final c in categories) {
      d.categories[c.uuid] = TextEditingController(text: c.conditions ?? '');
    }
    for (final s in schedules) {
      d.schedules
          .putIfAbsent(s.weekday, () => [])
          .add(ScheduleSlot(s.opensAt, s.closesAt));
    }
    d.unknownSchedule = schedules.isEmpty;
    return d;
  }

  void applyAddress(GeoAddress a) {
    street.text = a.street ?? '';
    number.text = a.number ?? '';
    neighborhood.text = a.neighborhood ?? '';
    city.text = a.city ?? '';
    state.text = (a.state ?? '').toUpperCase();
    postalCode.text = a.postalCode ?? '';
  }

  String? _opt(TextEditingController c) =>
      c.text.trim().isEmpty ? null : c.text.trim();

  List<Map<String, dynamic>> schedulePayload() => [
    if (!unknownSchedule)
      for (final e in schedules.entries)
        for (final s in e.value)
          {'weekday': e.key, 'opens_at': s.opensAt, 'closes_at': s.closesAt},
  ];

  Map<String, dynamic> toPayload({bool includeDescription = true}) => {
    'name': name.text.trim(),
    if (includeDescription) 'description': _opt(description),
    'point_type': pointType,
    'street': street.text.trim(),
    'number': _opt(number),
    'complement': _opt(complement),
    'neighborhood': _opt(neighborhood),
    'city': city.text.trim(),
    'state': state.text.trim().toUpperCase(),
    'postal_code': _opt(postalCode),
    'latitude': position?.lat,
    'longitude': position?.lng,
    'phone': _opt(phone),
    'email': _opt(email),
    'website': _websiteValue(),
    'categories': [
      for (final e in categories.entries)
        {
          'uuid': e.key,
          if (e.value.text.trim().isNotEmpty) 'conditions': e.value.text.trim(),
        },
    ],
    'schedules': schedulePayload(),
  };

  String? _websiteValue() {
    final w = _opt(website);
    if (w == null) return null;
    return w.startsWith('http://') || w.startsWith('https://')
        ? w
        : 'https://$w';
  }

  /// Valida os horários: formato, abertura antes do fechamento e sem
  /// sobreposição no mesmo dia (mesma regra do backend).
  String? scheduleError() {
    if (unknownSchedule) return null;
    final re = RegExp(r'^([01]\d|2[0-3]):[0-5]\d$');
    for (final e in schedules.entries) {
      final slots = [...e.value]
        ..sort((a, b) => a.opensAt.compareTo(b.opensAt));
      for (var i = 0; i < slots.length; i++) {
        final s = slots[i];
        if (!re.hasMatch(s.opensAt) || !re.hasMatch(s.closesAt)) {
          return '${Dates.weekdays[e.key]}: escolha os horários de abertura e fechamento.';
        }
        if (s.opensAt.compareTo(s.closesAt) >= 0) {
          return '${Dates.weekdays[e.key]}: o fechamento precisa ser depois da abertura.';
        }
        if (i > 0 && slots[i - 1].closesAt.compareTo(s.opensAt) > 0) {
          return '${Dates.weekdays[e.key]}: os horários não podem se sobrepor.';
        }
      }
    }
    return null;
  }

  void dispose() {
    for (final c in [
      name,
      description,
      street,
      number,
      complement,
      neighborhood,
      city,
      state,
      postalCode,
      phone,
      email,
      website,
      ...categories.values,
    ]) {
      c.dispose();
    }
  }
}

/// Campos de endereço (preenchidos pela geocodificação e corrigíveis).
class AddressFields extends StatelessWidget {
  const AddressFields({super.key, required this.draft, this.errors = const {}});

  final PointDraft draft;
  final Map<String, String?> errors;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 3,
              child: PillField(
                label: 'Rua:',
                controller: draft.street,
                errorText: errors['street'],
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: PillField(
                label: 'Número:',
                controller: draft.number,
                errorText: errors['number'],
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        PillField(
          label: 'Complemento (opcional):',
          controller: draft.complement,
          errorText: errors['complement'],
        ),
        const SizedBox(height: 10),
        PillField(
          label: 'Bairro:',
          controller: draft.neighborhood,
          errorText: errors['neighborhood'],
        ),
        const SizedBox(height: 10),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 3,
              child: PillField(
                label: 'Cidade:',
                controller: draft.city,
                errorText: errors['city'],
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: PillField(
                label: 'UF:',
                controller: draft.state,
                maxLength: 2,
                textCapitalization: TextCapitalization.characters,
                errorText: errors['state'],
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        PillField(
          label: 'CEP (opcional):',
          controller: draft.postalCode,
          keyboardType: TextInputType.number,
          errorText: errors['postal_code'],
        ),
      ],
    );
  }
}

/// "Tipo de local:" em lista.
class PointTypeField extends StatelessWidget {
  const PointTypeField({
    super.key,
    required this.value,
    required this.onChanged,
    this.errorText,
  });

  final String value;
  final ValueChanged<String> onChanged;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Padding(
          padding: EdgeInsets.only(bottom: 6, left: 2),
          child: Text('Tipo de local:', style: AppText.label),
        ),
        DropdownButtonFormField<String>(
          initialValue: value,
          isExpanded: true,
          decoration: InputDecoration(errorText: errorText),
          borderRadius: BorderRadius.circular(16),
          items: [
            for (final e in PointTypes.labels.entries)
              DropdownMenuItem(
                value: e.key,
                child: Text(e.value, style: AppText.bodyText),
              ),
          ],
          onChanged: (v) {
            if (v != null) onChanged(v);
          },
        ),
      ],
    );
  }
}

/// Categorias aceitas como seleção múltipla com os círculos coloridos,
/// e a condição opcional de cada uma.
class CategoryMultiSelect extends StatelessWidget {
  const CategoryMultiSelect({
    super.key,
    required this.categories,
    required this.draft,
    required this.onChanged,
    this.errorText,
  });

  final List<WasteCategory> categories;
  final PointDraft draft;
  final VoidCallback onChanged;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 12,
          children: [
            for (final c in categories)
              SizedBox(
                width: 96,
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () {
                    if (draft.categories.containsKey(c.uuid)) {
                      draft.categories.remove(c.uuid)?.dispose();
                    } else {
                      draft.categories[c.uuid] = TextEditingController();
                    }
                    onChanged();
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Column(
                      children: [
                        CategoryCircle(
                          color: c.color,
                          iconKey: c.iconKey,
                          size: 52,
                          selected: draft.categories.containsKey(c.uuid),
                          semanticLabel: c.name,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          c.name,
                          style: AppText.small,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
        if (errorText != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(errorText!, style: context.errorText),
          ),
        for (final c in categories)
          if (draft.categories.containsKey(c.uuid))
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: PillField(
                label: '${c.name} — alguma condição? (opcional)',
                hint: 'ex.: só pilhas pequenas',
                controller: draft.categories[c.uuid],
                maxLength: 255,
              ),
            ),
      ],
    );
  }
}

/// Horários: dias em pílulas; para cada dia, abertura e fechamento, com
/// "Adicionar outro horário" para turno duplo, e "Não sei o horário".
class ScheduleEditor extends StatelessWidget {
  const ScheduleEditor({
    super.key,
    required this.draft,
    required this.onChanged,
    this.allowUnknown = true,
    this.errorText,
  });

  final PointDraft draft;
  final VoidCallback onChanged;
  final bool allowUnknown;
  final String? errorText;

  Future<void> _pick(
    BuildContext context,
    ScheduleSlot slot,
    bool opens,
  ) async {
    final current = opens ? slot.opensAt : slot.closesAt;
    final parts = current.split(':');
    final initial = parts.length == 2
        ? TimeOfDay(
            hour: int.tryParse(parts[0]) ?? 8,
            minute: int.tryParse(parts[1]) ?? 0,
          )
        : TimeOfDay(hour: opens ? 8 : 17, minute: 0);
    final picked = await showTimePicker(
      context: context,
      initialTime: initial,
      helpText: opens ? 'Abre às' : 'Fecha às',
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (picked == null) return;
    final value =
        '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
    if (opens) {
      slot.opensAt = value;
    } else {
      slot.closesAt = value;
    }
    onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final days = draft.schedules.keys.toList()..sort();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (allowUnknown)
          CheckboxListTile(
            value: draft.unknownSchedule,
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: const Text('Não sei o horário', style: AppText.label),
            onChanged: (v) {
              draft.unknownSchedule = v ?? false;
              onChanged();
            },
          ),
        if (!draft.unknownSchedule) ...[
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (var d = 0; d < 7; d++)
                ChoicePill(
                  label: Dates.weekdaysShort[d],
                  selected: draft.schedules.containsKey(d),
                  onTap: () {
                    if (draft.schedules.containsKey(d)) {
                      draft.schedules.remove(d);
                    } else {
                      draft.schedules[d] = [ScheduleSlot('08:00', '17:00')];
                    }
                    onChanged();
                  },
                ),
            ],
          ),
          for (final d in days) ...[
            const SizedBox(height: 14),
            Text(Dates.weekdays[d], style: AppText.listTitle),
            for (final slot in draft.schedules[d]!)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(
                  children: [
                    Expanded(
                      child: _TimeButton(
                        label: 'Abre',
                        value: slot.opensAt,
                        onTap: () => _pick(context, slot, true),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _TimeButton(
                        label: 'Fecha',
                        value: slot.closesAt,
                        onTap: () => _pick(context, slot, false),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Remover horário',
                      onPressed: () {
                        draft.schedules[d]!.remove(slot);
                        if (draft.schedules[d]!.isEmpty) {
                          draft.schedules.remove(d);
                        }
                        onChanged();
                      },
                      icon: Icon(
                        PhosphorIconsRegular.trash,
                        color: context.eco.danger,
                      ),
                    ),
                  ],
                ),
              ),
            if (draft.schedules[d]!.length < 4)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () {
                    draft.schedules[d]!.add(ScheduleSlot('13:00', '17:00'));
                    onChanged();
                  },
                  icon: const Icon(PhosphorIconsRegular.plus, size: 18),
                  label: const Text('Adicionar outro horário'),
                ),
              ),
          ],
        ],
        if (errorText != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(errorText!, style: context.errorText),
          ),
      ],
    );
  }
}

class _TimeButton extends StatelessWidget {
  const _TimeButton({
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.eco.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: context.eco.line),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Row(
              children: [
                Icon(
                  PhosphorIconsRegular.clock,
                  size: 18,
                  color: context.eco.muted,
                ),
                const SizedBox(width: 6),
                Text('$label ', style: context.mutedText),
                Text(value, style: AppText.label),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
