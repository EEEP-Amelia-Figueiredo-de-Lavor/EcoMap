import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/eco_icons.dart';

import '../../../app/routes.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/theme/palette.dart';
import '../../../core/widgets/b_shell.dart';
import '../../../core/widgets/layout.dart';
import '../../../core/widgets/pill_button.dart';
import '../../../core/widgets/pill_field.dart';
import '../../../core/widgets/states.dart';
import '../../../core/widgets/category_circle.dart';
import '../../admin/presentation/admin_common.dart';
import '../../admin/presentation/contents_screen.dart';
import '../../auth/presentation/session.dart';
import '../../map/data/map_repository.dart';
import '../data/content_repository.dart';

/// "Aprenda" (seção 7.10): busca, filtro por categoria e lista em linhas.
class _LearnBody extends ConsumerStatefulWidget {
  const _LearnBody({this.initialSearch});

  final String? initialSearch;

  @override
  ConsumerState<_LearnBody> createState() => _LearnScreenState();
}

class _LearnScreenState extends ConsumerState<_LearnBody> {
  late final _search = TextEditingController(text: widget.initialSearch ?? '');
  Timer? _debounce;
  String? _category;
  final List<EducationalContent> _items = [];
  int _page = 1;
  bool _hasMore = false;
  bool _loading = false;
  Object? _error;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _load(reset: true);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _load({bool reset = false}) async {
    final id = ++_request;
    setState(() {
      _loading = true;
      _error = null;
      if (reset) {
        _items.clear();
        _page = 1;
      }
    });
    try {
      final result = await ref
          .read(contentRepositoryProvider)
          .contents(
            category: _category,
            search: _search.text.trim(),
            page: _page,
          );
      if (!mounted || id != _request) return;
      setState(() {
        _items.addAll(result.items);
        _hasMore = result.hasMore;
        _page = result.currentPage + 1;
      });
    } on ApiException catch (e) {
      if (mounted && id == _request) setState(() => _error = e);
    } finally {
      if (mounted && id == _request) setState(() => _loading = false);
    }
  }

  /// Administrador com permissão de conteúdos: cria um conteúdo novo daqui
  /// mesmo, no editor da área administrativa, e a lista recarrega na volta.
  Future<void> _newContent() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const ContentEditorScreen()),
    );
    if (!mounted) return;
    ref.invalidate(contentCategoriesProvider);
    _load(reset: true);
  }

  void _onSearch(String _) {
    _debounce?.cancel();
    _debounce = Timer(
      const Duration(milliseconds: 400),
      () => _load(reset: true),
    );
  }

  @override
  Widget build(BuildContext context) {
    final categories = ref.watch(contentCategoriesProvider).value ?? const [];
    final term = _search.text.trim();
    final p = context.eco;
    final wide = MediaQuery.sizeOf(context).width >= BShell.wideBreakpoint;
    final canManage =
        ref.watch(sessionProvider).user?.can('contents.manage') ?? false;
    final newButton = canManage
        ? NewButton(label: 'Novo conteúdo', onPressed: _newContent)
        : null;
    void pick(String? slug) {
      setState(() => _category = slug);
      _load(reset: true);
    }

    final results = <Widget>[
      if (_error != null && _items.isEmpty)
        ErrorMessage(error: _error!, onRetry: () => _load(reset: true))
      else if (_loading && _items.isEmpty)
        const LoadingMessage(text: 'Buscando conteúdos…')
      else if (_items.isEmpty)
        StateMessage(
          icon: PhosphorIconsRegular.bookOpen,
          message: term.isEmpty
              ? 'Ainda não há conteúdos publicados.'
              : "Nenhum conteúdo encontrado para '$term'. Tente outra palavra.",
        )
      else ...[
        for (final item in _items)
          if (wide) ...[
            _ArticleRow(item: item),
            Divider(height: 1, color: p.line),
          ] else ...[
            _ContentPlate(item: item),
            const SizedBox(height: 12),
          ],
        if (_hasMore)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Center(
              child: _loading
                  ? const CircularProgressIndicator()
                  : PillButton(
                      label: 'Ver mais',
                      compact: true,
                      variant: PillVariant.outline,
                      onPressed: _load,
                    ),
            ),
          ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              friendlyError(_error!),
              style: context.errorText.copyWith(color: p.danger),
              textAlign: TextAlign.center,
            ),
          ),
      ],
    ];

    final search = SearchPill(
      controller: _search,
      hint: 'Buscar conteúdos',
      onChanged: _onSearch,
      onSubmitted: (_) => _load(reset: true),
    );

    if (wide) {
      // PC: faixa de abertura com as categorias de lixo, temas numa coluna
      // de texto, artigos com miniatura e um quadro "Onde descartar?".
      final showAside = MediaQuery.sizeOf(context).width >= 1360;
      return EcoPage(
        title: 'Aprenda',
        showBack: false,
        trailing: newButton,
        maxWidth: 1200,
        children: [
          const _LearnBand(),
          const SizedBox(height: 28),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 200,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 14, 0, 10),
                      child: Text(
                        'Temas',
                        style: AppText.small.copyWith(
                          color: p.muted,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    _TopicLink(
                      label: 'Todos os conteúdos',
                      selected: _category == null,
                      onTap: () => pick(null),
                    ),
                    for (final c in categories)
                      _TopicLink(
                        label: c.name,
                        selected: _category == c.slug,
                        onTap: () => pick(c.slug),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 40),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [search, const SizedBox(height: 8), ...results],
                ),
              ),
              if (showAside) ...[
                const SizedBox(width: 40),
                const SizedBox(width: 260, child: _WhereToDispose()),
              ],
            ],
          ),
        ],
      );
    }

    return EcoPage(
      title: 'Aprenda',
      showBack: false,
      trailing: newButton,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Text(
            'Guias curtos para separar e descartar cada tipo de resíduo.',
            style: AppText.bodyText.copyWith(color: p.muted, fontSize: 16),
          ),
        ),
        search,
        const SizedBox(height: 12),
        if (categories.isNotEmpty)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ChoicePill(
                  label: 'Todos',
                  selected: _category == null,
                  onTap: () => pick(null),
                ),
                for (final c in categories) ...[
                  const SizedBox(width: 8),
                  ChoicePill(
                    label: c.name,
                    selected: _category == c.slug,
                    onTap: () => pick(c.slug),
                  ),
                ],
              ],
            ),
          ),
        const SizedBox(height: 12),
        ...results,
      ],
    );
  }
}

class _TopicLink extends StatelessWidget {
  const _TopicLink({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.eco;
    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          alignment: Alignment.centerLeft,
          padding: const EdgeInsets.only(left: 12),
          decoration: BoxDecoration(
            border: Border(
              left: BorderSide(
                color: selected ? p.primary : p.line,
                width: selected ? 3 : 1,
              ),
            ),
          ),
          child: Text(
            label,
            style: AppText.label.copyWith(
              color: selected ? p.ink : p.muted,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ),
      ),
    );
  }
}

/// Artigo no índice do PC: miniatura (capa ou ícone do tema), tema e
/// tempo em texto corrido, título maior e resumo.
class _ArticleRow extends StatelessWidget {
  const _ArticleRow({required this.item});

  final EducationalContent item;

  static IconData _iconFor(String? category) {
    final c = (category ?? '').toLowerCase();
    if (c.contains('recicl')) return PhosphorIconsRegular.recycle;
    if (c.contains('saúde') || c.contains('ambiente')) {
      return PhosphorIconsRegular.leaf;
    }
    return PhosphorIconsRegular.bookOpenText;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.eco;
    final meta = [
      if ((item.categoryName ?? '').isNotEmpty) item.categoryName!,
      if (item.readingLabel.isNotEmpty) item.readingLabel,
    ].join(' — ');
    final cover = item.coverUrl;
    return InkWell(
      onTap: () => context.push(Routes.article(item.slug)),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 20),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: SizedBox(
                width: 112,
                height: 84,
                child: cover != null && cover.isNotEmpty
                    ? Image.network(
                        cover,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => _thumb(p),
                      )
                    : _thumb(p),
              ),
            ),
            const SizedBox(width: 20),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(meta, style: AppText.small.copyWith(color: p.muted)),
                  const SizedBox(height: 4),
                  Text(
                    item.title,
                    style: AppText.sectionTitle.copyWith(
                      color: p.ink,
                      fontSize: 21,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (item.summary.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      item.summary,
                      style: AppText.reading.copyWith(color: p.muted),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _thumb(EcoPalette p) => ColoredBox(
    color: p.primarySoft,
    child: Center(
      child: Icon(_iconFor(item.categoryName), size: 34, color: p.primary),
    ),
  );
}

/// Faixa de abertura do "Aprenda" no PC: frase curta e as categorias de
/// lixo (cada uma abre os pontos de coleta dela).
class _LearnBand extends ConsumerWidget {
  const _LearnBand();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.eco;
    final cats = ref.watch(wasteCategoriesProvider).value ?? const [];
    return Container(
      padding: const EdgeInsets.fromLTRB(28, 24, 28, 24),
      decoration: BoxDecoration(
        color: p.primarySoft,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Descartar certo começa por separar bem.',
                  style: AppText.sectionTitle.copyWith(
                    color: p.ink,
                    fontSize: 24,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Guias curtos sobre cada tipo de resíduo, o que fazer antes '
                  'de levar ao ponto de coleta e por que isso importa.',
                  style: AppText.reading.copyWith(color: p.muted),
                ),
              ],
            ),
          ),
          if (cats.isNotEmpty) ...[
            const SizedBox(width: 32),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final c in cats)
                  Tooltip(
                    message: 'Pontos de coleta: ${c.name}',
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () =>
                          context.push(Routes.pointsOf(c.slug), extra: c),
                      child: CategoryCircle(
                        color: c.color,
                        iconKey: c.iconKey,
                        size: 48,
                        semanticLabel: c.name,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Quadro lateral: leva do conteúdo para a ação (mapa e sugestão de ponto).
class _WhereToDispose extends StatelessWidget {
  const _WhereToDispose();

  @override
  Widget build(BuildContext context) {
    final p = context.eco;
    return Container(
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: p.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(PhosphorIconsRegular.mapTrifold, color: p.primary, size: 28),
          const SizedBox(height: 10),
          Text(
            'Onde descartar?',
            style: AppText.sectionTitle.copyWith(color: p.ink, fontSize: 18),
          ),
          const SizedBox(height: 4),
          Text(
            'Veja no mapa os pontos de coleta mais perto de você.',
            style: AppText.bodyText.copyWith(color: p.muted),
          ),
          const SizedBox(height: 14),
          PillButton(
            label: 'Abrir o mapa',
            compact: true,
            expand: true,
            onPressed: () => context.go(Routes.home),
          ),
          const SizedBox(height: 4),
          TextButton(
            onPressed: () => context.push(Routes.suggest),
            child: const Text('Conhece um ponto? Sugira'),
          ),
        ],
      ),
    );
  }
}

/// "Aprenda" (versão B): mesmo conteúdo da versão A dentro da navegação da B.
class LearnScreen extends StatelessWidget {
  const LearnScreen({super.key, this.initialSearch});

  final String? initialSearch;

  @override
  Widget build(BuildContext context) => BShell(
    current: BDestination.learn,
    child: _LearnBody(initialSearch: initialSearch),
  );
}

/// Placa de conteúdo (celular, versão B): faixa verde à esquerda, rótulo da
/// categoria em caixa alta, título em Barlow Semi Condensed.
class _ContentPlate extends StatelessWidget {
  const _ContentPlate({required this.item});

  final EducationalContent item;

  @override
  Widget build(BuildContext context) {
    final p = context.eco;
    final meta = [
      if ((item.categoryName ?? '').isNotEmpty) item.categoryName!,
      if (item.readingLabel.isNotEmpty) item.readingLabel,
    ].join('  ·  ').toUpperCase();
    return Material(
      color: p.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: p.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push(Routes.article(item.slug)),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(width: 6, color: p.primary),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        meta,
                        style: SignText.label.copyWith(
                          color: p.muted,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        item.title,
                        style: AppText.listTitle.copyWith(
                          color: p.ink,
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          height: 1.1,
                        ),
                      ),
                      if (item.summary.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          item.summary,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.bodyText.copyWith(color: p.muted),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(right: 14),
                child: Icon(
                  PhosphorIconsRegular.arrowRight,
                  color: p.muted,
                  size: 20,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
