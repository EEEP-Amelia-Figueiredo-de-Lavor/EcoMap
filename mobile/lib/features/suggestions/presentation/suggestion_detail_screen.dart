import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/eco_icons.dart';

import '../../../core/theme/app_text.dart';
import '../../../core/theme/palette.dart';
import '../../../core/utils/dates.dart';
import '../../../core/widgets/category_circle.dart';
import '../../../core/widgets/layout.dart';
import '../../../core/widgets/pill_button.dart';
import '../../../core/widgets/states.dart';
import '../../map/domain/models.dart';
import '../data/suggestion_repository.dart';
import 'my_suggestions_screen.dart';

/// Dados enviados e, se recusada, o motivo completo.
class SuggestionDetailScreen extends ConsumerWidget {
  const SuggestionDetailScreen({super.key, required this.uuid});

  final String uuid;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(suggestionDetailProvider(uuid));
    return EcoPage(
      title: 'Sua sugestão',
      titleStyle: AppText.sectionTitle,
      children: [
        async.when(
          loading: () => const LoadingMessage(),
          error: (e, _) => ErrorMessage(
            error: e,
            onRetry: () => ref.invalidate(suggestionDetailProvider(uuid)),
          ),
          data: (s) => _Detail(s),
        ),
      ],
    );
  }
}

class _Detail extends StatelessWidget {
  const _Detail(this.s);

  final Suggestion s;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(s.name, style: AppText.sectionTitle),
        const SizedBox(height: 6),
        SuggestionStatusLine(s),
        if (s.isRejected) ...[
          const SizedBox(height: 14),
          NoticeBox(
            icon: PhosphorIconsRegular.xCircle,
            color: context.eco.danger,
            text: [
              if ((s.rejectionReason ?? '').isNotEmpty) '${s.rejectionReason}.',
              if ((s.rejectionComment ?? '').isNotEmpty) s.rejectionComment!,
            ].join(' '),
          ),
        ],
        if (s.isOnMap) ...[
          const SizedBox(height: 14),
          Center(
            child: PillButton(
              label: 'Ver no mapa',
              compact: true,
              onPressed: () => openApprovedOnMap(context, s),
            ),
          ),
        ],
        const SectionTitle('Dados enviados'),
        _Row('Tipo', s.pointTypeLabel),
        _Row('Endereço', s.address.formatted),
        if ((s.phone ?? '').isNotEmpty) _Row('Telefone', s.phone!),
        if ((s.website ?? '').isNotEmpty) _Row('Site', s.website!),
        _Row('Enviada em', Dates.dateTime(s.createdAt)),
        if (s.reviewedAt != null)
          _Row('Avaliada em', Dates.dateTime(s.reviewedAt)),
        const SectionTitle('Categorias'),
        for (final c in s.categories)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                CategoryCircle(color: c.color, iconKey: c.iconKey, size: 32),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    (c.conditions ?? '').isEmpty
                        ? c.name
                        : '${c.name} — ${c.conditions}',
                    style: AppText.bodyText,
                  ),
                ),
              ],
            ),
          ),
        const SectionTitle('Horários'),
        if (s.schedules.isEmpty)
          const Text('Horário não informado', style: AppText.bodyText)
        else
          for (var d = 0; d < 7; d++)
            if (s.schedules.any((x) => x.weekday == d))
              _Row(
                Dates.weekdays[d],
                s.schedules
                    .where((x) => x.weekday == d)
                    .map((x) => '${x.opensAt}–${x.closesAt}')
                    .join(', '),
              ),
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(width: 110, child: Text(label, style: context.mutedText)),
        Expanded(child: Text(value, style: AppText.bodyText)),
      ],
    ),
  );
}
