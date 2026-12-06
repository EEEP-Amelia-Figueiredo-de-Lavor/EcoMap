import 'package:go_router/go_router.dart';
import 'package:flutter/material.dart';

import '../../../app/routes.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/theme/palette.dart';
import '../../../core/widgets/category_circle.dart';
import '../../../core/widgets/layout.dart';
import '../domain/models.dart';

/// Guia da categoria (seção 7.9): painel que sobe ao tocar no indicador.
Future<void> showCategoryGuide(BuildContext context, WasteCategory category) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        minChildSize: 0.35,
        maxChildSize: 0.92,
        builder: (context, scroll) => ContentWidth(
          child: ListView(
            controller: scroll,
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
            children: [
              Row(
                children: [
                  CategoryCircle(
                    color: category.color,
                    iconKey: category.iconKey,
                    size: 56,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      category.name.toUpperCase(),
                      style: AppText.sectionTitle,
                    ),
                  ),
                ],
              ),
              if ((category.description ?? '').isNotEmpty) ...[
                const SizedBox(height: 14),
                Text(category.description!, style: AppText.reading),
              ],
              const SectionTitle('Como descartar'),
              _Paragraphs(
                category.disposalGuidance,
                empty: 'Orientação ainda não cadastrada.',
              ),
              const SectionTitle('Por que isso importa'),
              _Paragraphs(
                category.healthRiskNotes,
                empty: 'Informação ainda não cadastrada.',
              ),
              const SizedBox(height: 16),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () {
                    Navigator.of(sheetContext).pop();
                    context.push(
                      Uri(
                        path: Routes.learn,
                        queryParameters: {'search': category.name},
                      ).toString(),
                    );
                  },
                  child: Text(
                    'Ver conteúdos sobre ${category.name.toLowerCase()} →',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

class _Paragraphs extends StatelessWidget {
  const _Paragraphs(this.text, {required this.empty});

  final String? text;
  final String empty;

  @override
  Widget build(BuildContext context) {
    final value = (text ?? '').trim();
    if (value.isEmpty) return Text(empty, style: context.mutedText);
    final parts = value
        .split(RegExp(r'\n\s*\n|\n'))
        .where((p) => p.trim().isNotEmpty);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final p in parts)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(p.trim(), style: AppText.reading),
          ),
      ],
    );
  }
}
