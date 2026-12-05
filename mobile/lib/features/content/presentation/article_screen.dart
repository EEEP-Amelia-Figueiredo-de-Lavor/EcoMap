import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/widgets/layout.dart';
import '../../../core/widgets/markdown_view.dart';
import '../../../core/widgets/states.dart';
import '../data/content_repository.dart';

/// Leitura de um conteúdo educativo.
class ArticleScreen extends ConsumerWidget {
  const ArticleScreen({super.key, required this.slug});

  final String slug;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final content = ref.watch(contentDetailProvider(slug));
    return EcoPage(
      title: 'Aprenda',
      children: [
        content.when(
          loading: () => const LoadingMessage(),
          error: (e, _) => ErrorMessage(
            error: e,
            onRetry: () => ref.invalidate(contentDetailProvider(slug)),
          ),
          data: (c) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(c.title, style: AppText.screenTitle.copyWith(fontSize: 30)),
              const SizedBox(height: 6),
              Text(
                [
                  c.categoryName,
                  c.readingLabel,
                ].where((e) => e != null && e.isNotEmpty).join(' · '),
                style: AppText.muted,
              ),
              if (c.coverUrl != null) ...[
                const SizedBox(height: 16),
                ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: Image.network(
                    c.coverUrl!,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              MarkdownView(c.body ?? ''),
              if ((c.sourceReference ?? '').isNotEmpty) ...[
                const SizedBox(height: 24),
                const Divider(color: AppColors.divider),
                const SizedBox(height: 8),
                Text.rich(
                  TextSpan(
                    children: [
                      const TextSpan(
                        text: 'Fonte: ',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      TextSpan(text: c.sourceReference),
                    ],
                  ),
                  style: AppText.small,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
