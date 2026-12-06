import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/eco_icons.dart';

import '../../../app/routes.dart';
import '../../../core/theme/palette.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/links.dart';
import '../../../core/widgets/pill_button.dart';
import '../../../core/widgets/states.dart';
import '../data/map_repository.dart';
import '../domain/models.dart';

/// Painel com os dados do ponto (tela 05): embaixo do mapa no celular, ao
/// lado no PC.
class PointDetailsPanel extends ConsumerStatefulWidget {
  const PointDetailsPanel({
    super.key,
    required this.uuid,
    required this.onClose,
    this.onRoute,
  });

  final String uuid;
  final VoidCallback onClose;

  /// "Como chegar": traça a rota no próprio mapa. Sem ele, abre o app de
  /// mapas do aparelho.
  final ValueChanged<CollectionPoint>? onRoute;

  @override
  ConsumerState<PointDetailsPanel> createState() => _PointDetailsPanelState();
}

class _PointDetailsPanelState extends ConsumerState<PointDetailsPanel> {
  bool _showWeek = false;

  @override
  Widget build(BuildContext context) {
    final point = ref.watch(pointDetailProvider(widget.uuid));
    return Material(
      color: context.eco.bg,
      child: point.when(
        loading: () => const LoadingMessage(text: 'Carregando o ponto…'),
        error: (e, _) => ErrorMessage(
          error: e,
          onRetry: () => ref.invalidate(pointDetailProvider(widget.uuid)),
        ),
        data: (p) => _content(p),
      ),
    );
  }

  void _route(CollectionPoint p) {
    final onRoute = widget.onRoute;
    if (onRoute != null) {
      onRoute(p);
    } else {
      openDirections(context, p.position);
    }
  }

  Widget _content(CollectionPoint p) {
    final e = context.eco;
    final status = p.openingStatus;
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 8, 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'PONTO DE COLETA',
                      style: SignText.label.copyWith(color: e.muted),
                    ),
                    const SizedBox(height: 2),
                    Semantics(
                      header: true,
                      child: Text(
                        p.name,
                        style: AppText.screenTitle.copyWith(
                          color: e.ink,
                          fontSize: 24,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Fechar detalhes',
                onPressed: widget.onClose,
                icon: Icon(PhosphorIconsRegular.x, color: e.muted),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
          child: Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              PillButton(
                label: 'Como chegar',
                compact: true,
                icon: PhosphorIconsRegular.navigationArrow,
                onPressed: () => _route(p),
              ),
              PillButton(
                label: 'Tipos aceitos',
                compact: true,
                variant: PillVariant.outline,
                icon: PhosphorIconsRegular.recycle,
                onPressed: () => context.push(Routes.typesOf(p.uuid), extra: p),
              ),
            ],
          ),
        ),
        Divider(height: 1, color: e.line),
        const SizedBox(height: 6),
        _Line(
          icon: PhosphorIconsRegular.mapPin,
          text: p.address.formatted,
          tooltip: 'Ver o caminho até o ponto',
          onTap: () => _route(p),
        ),
        _Line(
          icon: PhosphorIconsRegular.clock,
          rich: _statusText(status),
          trailing: p.schedules.isEmpty
              ? null
              : Icon(
                  _showWeek
                      ? PhosphorIconsRegular.caretUp
                      : PhosphorIconsRegular.caretDown,
                  size: 18,
                  color: e.muted,
                ),
          onTap: p.schedules.isEmpty
              ? null
              : () => setState(() => _showWeek = !_showWeek),
        ),
        if (_showWeek) _Week(p.schedules),
        if (p.website != null && p.website!.isNotEmpty)
          _Line(
            icon: PhosphorIconsRegular.globe,
            text: p.website!
                .replaceFirst(RegExp(r'^https?://'), '')
                .replaceFirst(RegExp(r'/$'), ''),
            onTap: () => openExternalUrl(context, p.website!),
          ),
        if (p.phone != null && p.phone!.isNotEmpty)
          _Line(
            icon: PhosphorIconsRegular.phone,
            text: p.phone!,
            onTap: () => callPhone(context, p.phone!),
          ),
      ],
    );
  }

  TextSpan _statusText(OpeningStatus? status) {
    final s = status ?? const OpeningStatus(state: 'unknown', label: '');
    if (s.state == 'unknown') {
      return const TextSpan(text: 'Horário não informado');
    }
    final parts = s.label.split(' · ');
    final head = parts.first;
    final tail = parts.length > 1 ? ' · ${parts.sublist(1).join(' · ')}' : '';
    return TextSpan(
      children: [
        TextSpan(
          text: head,
          style: TextStyle(
            color: s.isOpen ? context.eco.primary : context.eco.danger,
            fontWeight: FontWeight.w600,
          ),
        ),
        TextSpan(text: tail),
      ],
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({
    required this.icon,
    this.text,
    this.rich,
    this.onTap,
    this.trailing,
    this.tooltip,
  });

  final IconData icon;
  final String? text;
  final TextSpan? rich;
  final VoidCallback? onTap;
  final Widget? trailing;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final content = InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 8, 8),
          child: Row(
            children: [
              Icon(icon, color: context.eco.primary, size: 24),
              const SizedBox(width: 16),
              Expanded(
                child: rich != null
                    ? Text.rich(
                        rich!,
                        style: AppText.bodyText.copyWith(
                          color: context.eco.ink,
                        ),
                      )
                    : Text(
                        text ?? '',
                        style: AppText.bodyText.copyWith(
                          color: context.eco.ink,
                        ),
                      ),
              ),
              if (trailing != null) ...[const SizedBox(width: 6), trailing!],
            ],
          ),
        ),
      ),
    );
    return tooltip == null
        ? content
        : Tooltip(message: tooltip!, child: content);
  }
}

class _Week extends StatelessWidget {
  const _Week(this.schedules);

  final List<Schedule> schedules;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(60, 0, 20, 8),
      child: Column(
        children: [
          for (var d = 0; d < 7; d++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 72,
                    child: Text(Dates.weekdays[d], style: AppText.small),
                  ),
                  Expanded(child: Text(_hours(d), style: AppText.small)),
                ],
              ),
            ),
        ],
      ),
    );
  }

  String _hours(int day) {
    final list = schedules.where((s) => s.weekday == day).toList()
      ..sort((a, b) => a.opensAt.compareTo(b.opensAt));
    if (list.isEmpty) return 'Fechado';
    return list.map((s) => '${s.opensAt}–${s.closesAt}').join(', ');
  }
}
