import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/eco_icons.dart';

import '../../../app/routes.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/widgets/layout.dart';
import '../../../core/widgets/pill_button.dart';
import '../../../core/widgets/pill_field.dart';
import '../../../core/widgets/states.dart';
import '../data/content_repository.dart';

/// "Aprenda" (seção 7.10): busca, filtro por categoria e lista em linhas.
class LearnScreen extends ConsumerStatefulWidget {
  const LearnScreen({super.key, this.initialSearch});

  final String? initialSearch;

  @override
  ConsumerState<LearnScreen> createState() => _LearnScreenState();
}

class _LearnScreenState extends ConsumerState<LearnScreen> {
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
    return EcoPage(
      title: 'Aprenda',
      children: [
        SearchPill(
          controller: _search,
          hint: 'Buscar conteúdos',
          onChanged: _onSearch,
          onSubmitted: (_) => _load(reset: true),
        ),
        const SizedBox(height: 12),
        if (categories.isNotEmpty)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ChoicePill(
                  label: 'Todos',
                  selected: _category == null,
                  onTap: () {
                    setState(() => _category = null);
                    _load(reset: true);
                  },
                ),
                for (final c in categories) ...[
                  const SizedBox(width: 8),
                  ChoicePill(
                    label: c.name,
                    selected: _category == c.slug,
                    onTap: () {
                      setState(() => _category = c.slug);
                      _load(reset: true);
                    },
                  ),
                ],
              ],
            ),
          ),
        const SizedBox(height: 12),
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
          for (final item in _items) ...[
            InkWell(
              onTap: () => context.push(Routes.article(item.slug)),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.title, style: AppText.listTitle),
                    if (item.summary.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        item.summary,
                        style: AppText.bodyText,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                    const SizedBox(height: 4),
                    Text(
                      [
                        item.categoryName,
                        item.readingLabel,
                      ].where((e) => e != null && e.isNotEmpty).join(' · '),
                      style: AppText.muted,
                    ),
                  ],
                ),
              ),
            ),
            const ThinDivider(),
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
                style: AppText.error,
                textAlign: TextAlign.center,
              ),
            ),
        ],
      ],
    );
  }
}
