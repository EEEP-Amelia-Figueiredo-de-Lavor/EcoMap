import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../utils/links.dart';

/// Markdown dos conteúdos e textos legais. HTML não é interpretado e só
/// links https são abertos, sempre no navegador do sistema.
class MarkdownView extends StatelessWidget {
  const MarkdownView(this.data, {super.key});

  final String data;

  @override
  Widget build(BuildContext context) {
    return MarkdownBody(
      data: data,
      selectable: true,
      softLineBreak: true,
      onTapLink: (text, href, title) {
        if (href != null) openExternalUrl(context, href);
      },
      styleSheet: MarkdownStyleSheet(
        p: AppText.reading,
        h1: AppText.sectionTitle,
        h2: AppText.listTitle.copyWith(fontSize: 22),
        h3: AppText.listTitle,
        listBullet: AppText.reading,
        a: AppText.reading.copyWith(
          color: AppColors.link,
          decoration: TextDecoration.underline,
        ),
        strong: AppText.reading.copyWith(fontWeight: FontWeight.w700),
        em: AppText.reading.copyWith(fontStyle: FontStyle.italic),
        blockquote: AppText.reading.copyWith(color: AppColors.iconMuted),
        blockquoteDecoration: const BoxDecoration(
          border: Border(left: BorderSide(color: AppColors.primary, width: 4)),
        ),
        blockSpacing: 14,
        code: AppText.small.copyWith(fontFamily: 'monospace'),
      ),
    );
  }
}
