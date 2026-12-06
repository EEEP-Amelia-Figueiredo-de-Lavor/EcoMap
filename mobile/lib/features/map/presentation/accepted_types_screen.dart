import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/eco_icons.dart';

import '../../../core/theme/app_text.dart';
import '../../../core/theme/palette.dart';
import '../../../core/widgets/category_circle.dart';
import '../../../core/widgets/layout.dart';
import '../../../core/widgets/pill_field.dart';
import '../../../core/widgets/states.dart';
import '../data/map_repository.dart';
import '../domain/models.dart';

/// Tela 06: o que o ponto aceita. A busca filtra a lista localmente.
class AcceptedTypesScreen extends ConsumerStatefulWidget {
  const AcceptedTypesScreen({super.key, required this.uuid, this.point});

  final String uuid;
  final CollectionPoint? point;

  @override
  ConsumerState<AcceptedTypesScreen> createState() =>
      _AcceptedTypesScreenState();
}

class _AcceptedTypesScreenState extends ConsumerState<AcceptedTypesScreen> {
  String _query = '';

  static String _norm(String s) {
    const from = 'áàâãäéèêëíìîïóòôõöúùûüçÁÀÂÃÄÉÈÊËÍÌÎÏÓÒÔÕÖÚÙÛÜÇ';
    const to = 'aaaaaeeeeiiiiooooouuuucAAAAAEEEEIIIIOOOOOUUUUC';
    final b = StringBuffer();
    for (final ch in s.characters) {
      final i = from.indexOf(ch);
      b.write(i >= 0 ? to[i] : ch);
    }
    return b.toString().toLowerCase();
  }

  @override
  Widget build(BuildContext context) {
    final async = widget.point != null
        ? AsyncValue<CollectionPoint>.data(widget.point!)
        : ref.watch(pointDetailProvider(widget.uuid));
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Container(
              color: context.eco.bg,
              padding: const EdgeInsets.only(bottom: 20),
              child: EcoHeader(
                title: 'PONTOS DE COLETA',
                titleStyle: AppText.sectionTitle,
                trailing: CloseCircleButton(onPressed: () => context.pop()),
              ),
            ),
            Expanded(
              child: ColoredBox(
                color: context.eco.card,
                child: async.when(
                  loading: () => const LoadingMessage(),
                  error: (e, _) => ErrorMessage(
                    error: e,
                    onRetry: () =>
                        ref.invalidate(pointDetailProvider(widget.uuid)),
                  ),
                  data: _content,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _content(CollectionPoint p) {
    final q = _norm(_query.trim());
    final items = p.categories.where((c) {
      if (q.isEmpty) return true;
      return _norm(c.name).contains(q) || _norm(c.conditions ?? '').contains(q);
    }).toList();
    final description = p.description ?? '';
    final descriptionMatches = q.isEmpty || _norm(description).contains(q);

    return ContentWidth(
      child: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
            child: Text(p.name.toUpperCase(), style: AppText.pointName),
          ),
          const ThinDivider(),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
            child: SearchPill(
              hint: 'Buscar no que este local aceita',
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          if (items.isEmpty && !(description.isNotEmpty && descriptionMatches))
            Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                p.categories.isEmpty
                    ? 'Este local ainda não informou o que aceita.'
                    : 'Nada encontrado para "${_query.trim()}".',
                style: AppText.bodyText,
              ),
            ),
          for (final c in items)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CategoryCircle(color: c.color, iconKey: c.iconKey, size: 44),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(c.name.toUpperCase(), style: AppText.categoryName),
                        const SizedBox(height: 2),
                        Text(
                          (c.conditions ?? '').isEmpty
                              ? 'Aceita sem condições específicas.'
                              : c.conditions!,
                          style: AppText.bodyText,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          if (description.isNotEmpty && descriptionMatches) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 6),
              child: Row(
                children: [
                  Icon(
                    PhosphorIconsRegular.info,
                    color: context.eco.primary,
                    size: 22,
                  ),
                  const SizedBox(width: 8),
                  const Text('Sobre o local', style: AppText.listTitle),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Text(
                description,
                style: AppText.reading,
                textAlign: TextAlign.justify,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
