import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/eco_icons.dart';

import '../../../app/routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/links.dart';
import '../../../core/widgets/layout.dart';
import '../../../core/widgets/states.dart';
import '../data/map_repository.dart';
import '../domain/models.dart';

/// Painel inferior com os dados do ponto (tela 05).
class PointDetailsPanel extends ConsumerStatefulWidget {
  const PointDetailsPanel({
    super.key,
    required this.uuid,
    required this.onClose,
  });

  final String uuid;
  final VoidCallback onClose;

  @override
  ConsumerState<PointDetailsPanel> createState() => _PointDetailsPanelState();
}

class _PointDetailsPanelState extends ConsumerState<PointDetailsPanel> {
  bool _showWeek = false;

  @override
  Widget build(BuildContext context) {
    final point = ref.watch(pointDetailProvider(widget.uuid));
    return Material(
      color: AppColors.card,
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

  Widget _content(CollectionPoint p) {
    final status = p.openingStatus;
    return Stack(
      children: [
        ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 14, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        p.name.toUpperCase(),
                        style: AppText.pointName,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Fechar detalhes',
                    onPressed: widget.onClose,
                    icon: const Icon(
                      PhosphorIconsRegular.caretDown,
                      color: AppColors.iconMuted,
                    ),
                  ),
                ],
              ),
            ),
            const ThinDivider(),
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.only(right: 140),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Line(
                    icon: PhosphorIconsRegular.mapPin,
                    text: p.address.formatted,
                    tooltip: 'Ver rotas até o ponto',
                    onTap: () => openDirections(context, p.position),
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
                            color: AppColors.iconMuted,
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
              ),
            ),
          ],
        ),
        Positioned(
          right: 18,
          bottom: 18,
          child: _TypesButton(
            onTap: () => context.push(Routes.typesOf(p.uuid), extra: p),
          ),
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
          style: TextStyle(color: s.isOpen ? AppColors.link : AppColors.close),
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
              Icon(icon, color: AppColors.primary, size: 26),
              const SizedBox(width: 18),
              Expanded(
                child: rich != null
                    ? Text.rich(rich!, style: AppText.bodyText)
                    : Text(text ?? '', style: AppText.bodyText),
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
      padding: const EdgeInsets.fromLTRB(64, 0, 8, 8),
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

/// Botão circular TIPOS (`secondaryAction`, texto branco + lixeira).
class _TypesButton extends StatelessWidget {
  const _TypesButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Tipos aceitos',
      excludeSemantics: true,
      child: Material(
        color: AppColors.secondaryAction,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: 104,
            height: 104,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  'TIPOS',
                  style: AppText.button.copyWith(color: AppColors.onColor),
                ),
                const Icon(
                  PhosphorIconsRegular.trash,
                  color: AppColors.onColor,
                  size: 34,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
