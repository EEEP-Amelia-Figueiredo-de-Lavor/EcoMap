import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/eco_icons.dart';

import '../../../app/routes.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/theme/palette.dart';
import '../../../core/utils/dates.dart';
import '../../../core/widgets/category_circle.dart';
import '../../../core/widgets/layout.dart';
import '../../../core/widgets/pill_button.dart';
import '../../../core/widgets/states.dart';
import '../../map/domain/models.dart';
import '../../map/presentation/points_map_screen.dart';
import '../data/suggestion_repository.dart';

/// Situação com ícone + texto (nunca só cor).
class SuggestionStatusLine extends StatelessWidget {
  const SuggestionStatusLine(this.s, {super.key});

  final Suggestion s;

  @override
  Widget build(BuildContext context) {
    final (icon, color, text) = switch (s.statusValue) {
      'pending' => (
        PhosphorIconsRegular.clock,
        context.eco.muted,
        'Em avaliação',
      ),
      'active' => (
        PhosphorIconsBold.checkCircle,
        context.eco.primary,
        'Aprovado — já está no mapa',
      ),
      'inactive' => (
        PhosphorIconsRegular.prohibit,
        context.eco.muted,
        'Aprovado — fora do mapa no momento',
      ),
      _ => (PhosphorIconsBold.xCircle, context.eco.danger, 'Não aprovado'),
    };
    return Row(
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 6),
        Flexible(
          child: Text(text, style: AppText.small.copyWith(color: color)),
        ),
      ],
    );
  }
}

/// Abre o mapa já no ponto aprovado.
void openApprovedOnMap(BuildContext context, Suggestion s) {
  if (s.categories.isEmpty) return;
  final c = s.categories.first;
  context.push(
    Routes.pointsOf(c.slug),
    extra: PointsRouteArgs(
      focusPoint: s.uuid,
      center: s.position,
      category: WasteCategory(
        uuid: c.uuid,
        name: c.name,
        slug: c.slug,
        colorHex: c.colorHex,
        iconKey: c.iconKey,
      ),
    ),
  );
}

class MySuggestionsScreen extends ConsumerStatefulWidget {
  const MySuggestionsScreen({super.key});

  @override
  ConsumerState<MySuggestionsScreen> createState() =>
      _MySuggestionsScreenState();
}

class _MySuggestionsScreenState extends ConsumerState<MySuggestionsScreen> {
  final List<Suggestion> _items = [];
  int _page = 1;
  bool _hasMore = false;
  bool _loading = false;
  bool _loaded = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load(reset: true);
  }

  Future<void> _load({bool reset = false}) async {
    setState(() {
      _loading = true;
      _error = null;
      if (reset) {
        _page = 1;
      }
    });
    try {
      final result = await ref
          .read(suggestionRepositoryProvider)
          .mine(page: _page);
      if (!mounted) return;
      setState(() {
        if (reset) _items.clear();
        _items.addAll(result.items);
        _hasMore = result.hasMore;
        _page = result.currentPage + 1;
        _loaded = true;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return EcoPage(
      title: 'Minhas sugestões',
      titleStyle: AppText.sectionTitle,
      children: [
        if (_error != null && _items.isEmpty)
          ErrorMessage(error: _error!, onRetry: () => _load(reset: true))
        else if (!_loaded)
          const LoadingMessage()
        else if (_items.isEmpty)
          StateMessage(
            icon: PhosphorIconsRegular.mapPinPlus,
            message: 'Você ainda não sugeriu nenhum ponto. Conhece um local de descarte que não está no mapa?',
            actionLabel: 'Cadastrar novo ponto',
            onAction: () => context.push(Routes.suggest),
          )
        else ...[
          for (final s in _items) ...[
            InkWell(
              onTap: () {
                if (s.isOnMap) {
                  openApprovedOnMap(context, s);
                } else {
                  context.push(Routes.suggestion(s.uuid));
                }
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(child: Text(s.name, style: AppText.listTitle)),
                        for (final c in s.categories.take(4))
                          Padding(
                            padding: const EdgeInsets.only(left: 4),
                            child: CategoryCircle(
                              color: c.color,
                              iconKey: c.iconKey,
                              size: 24,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      [
                        s.address.short,
                        Dates.date(s.createdAt),
                      ].where((e) => e.isNotEmpty).join(' · '),
                      style: context.mutedText,
                    ),
                    const SizedBox(height: 4),
                    SuggestionStatusLine(s),
                    if (s.isRejected && (s.rejectionComment ?? '').isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2, left: 24),
                        child: Text(
                          s.rejectionComment!,
                          style: AppText.small,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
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
          const SizedBox(height: 20),
          Center(
            child: PillButton(
              label: 'Cadastrar novo ponto',
              compact: true,
              onPressed: () => context.push(Routes.suggest),
            ),
          ),
        ],
      ],
    );
  }
}
