import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_text.dart';
import '../../../core/theme/palette.dart';
import '../../../core/widgets/layout.dart';
import '../../../core/widgets/markdown_view.dart';
import '../../../core/widgets/states.dart';
import '../../map/data/map_repository.dart';

/// Termos de uso e Política de privacidade, lidos no próprio app.
class LegalScreen extends ConsumerWidget {
  const LegalScreen({super.key, required this.document});

  final String document;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final doc = ref.watch(legalProvider(document));
    final fallbackTitle = document == 'privacy-policy'
        ? 'Política de privacidade'
        : 'Termos de uso';
    return EcoPage(
      title: doc.value?.title ?? fallbackTitle,
      titleStyle: AppText.sectionTitle,
      children: [
        doc.when(
          loading: () => const LoadingMessage(),
          error: (e, _) => ErrorMessage(
            error: e,
            onRetry: () => ref.invalidate(legalProvider(document)),
          ),
          data: (d) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Versão ${d.version}', style: context.mutedText),
              const SizedBox(height: 12),
              MarkdownView(d.body),
            ],
          ),
        ),
      ],
    );
  }
}
