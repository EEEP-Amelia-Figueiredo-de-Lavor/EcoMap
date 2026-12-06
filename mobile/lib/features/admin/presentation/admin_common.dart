import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/eco_icons.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/network/paginated.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/theme/palette.dart';
import '../../../core/widgets/layout.dart';
import '../../../core/widgets/pill_button.dart';
import '../../../core/widgets/states.dart';
import '../../auth/presentation/session.dart';

/// Mostra [child] só se o perfil tiver a [permission]; senão, a mensagem
/// "Você não tem permissão". A proteção real é a da API.
class PermissionGate extends ConsumerWidget {
  const PermissionGate({
    super.key,
    required this.permission,
    required this.child,
    this.title = 'Administração',
  });

  final String permission;
  final Widget child;
  final String title;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(sessionProvider).user;
    if (user != null && user.can(permission)) return child;
    return EcoPage(
      title: title,
      titleStyle: AppText.sectionTitle,
      children: const [
        StateMessage(
          icon: PhosphorIconsRegular.lockKey,
          message: ApiException.forbiddenMessage,
        ),
      ],
    );
  }
}

/// Botão "Novo" do cabeçalho.
class NewButton extends StatelessWidget {
  const NewButton({super.key, required this.onPressed, this.label = 'Novo'});

  final VoidCallback onPressed;
  final String label;

  @override
  Widget build(BuildContext context) => PillButton(
    label: label,
    compact: true,
    uppercase: false,
    icon: PhosphorIconsRegular.plus,
    onPressed: onPressed,
  );
}

/// Ícone de funil que abre o painel de filtros.
class FilterButton extends StatelessWidget {
  const FilterButton({super.key, required this.onPressed, this.active = false});

  final VoidCallback onPressed;
  final bool active;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: 'Filtros',
    onPressed: onPressed,
    style: IconButton.styleFrom(
      backgroundColor: active ? context.eco.primarySoft : context.eco.card,
      side: BorderSide(color: active ? context.eco.primary : context.eco.line),
      minimumSize: const Size(48, 48),
    ),
    icon: Icon(
      active ? PhosphorIconsFill.funnel : PhosphorIconsRegular.funnel,
      color: active ? context.eco.primary : context.eco.ink,
    ),
  );
}

/// Lista paginada com "Ver mais", carregando, vazio e erro. Troque a
/// [resetKey] para recarregar do início (busca, filtros).
class PagedList<T> extends StatefulWidget {
  const PagedList({
    super.key,
    required this.load,
    required this.itemBuilder,
    required this.resetKey,
    this.emptyMessage = 'Nada encontrado.',
    this.emptyIcon = PhosphorIconsRegular.listMagnifyingGlass,
    this.header,
    this.cards = false,
  });

  /// Itens já desenhados como cartões (sem divisória entre eles).
  final bool cards;

  final Future<Paginated<T>> Function(int page) load;
  final Widget Function(BuildContext context, T item, VoidCallback reload)
  itemBuilder;
  final Object resetKey;
  final String emptyMessage;
  final IconData emptyIcon;
  final Widget Function(int total)? header;

  @override
  State<PagedList<T>> createState() => _PagedListState<T>();
}

class _PagedListState<T> extends State<PagedList<T>> {
  final List<T> _items = [];
  int _page = 1;
  int _total = 0;
  bool _hasMore = false;
  bool _loading = false;
  bool _loaded = false;
  Object? _error;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _fetch(reset: true);
  }

  @override
  void didUpdateWidget(covariant PagedList<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.resetKey != widget.resetKey) _fetch(reset: true);
  }

  Future<void> _fetch({bool reset = false}) async {
    final id = ++_request;
    setState(() {
      _loading = true;
      _error = null;
      if (reset) {
        _page = 1;
        _loaded = false;
      }
    });
    try {
      final result = await widget.load(_page);
      if (!mounted || id != _request) return;
      setState(() {
        if (reset) _items.clear();
        _items.addAll(result.items);
        _hasMore = result.hasMore;
        _total = result.total;
        _page = result.currentPage + 1;
        _loaded = true;
      });
    } on ApiException catch (e) {
      if (mounted && id == _request) setState(() => _error = e);
    } finally {
      if (mounted && id == _request) setState(() => _loading = false);
    }
  }

  void _reload() => _fetch(reset: true);

  @override
  Widget build(BuildContext context) {
    if (_error != null && _items.isEmpty) {
      return ErrorMessage(error: _error!, onRetry: _reload);
    }
    if (!_loaded) return const LoadingMessage();
    if (_items.isEmpty) {
      return StateMessage(icon: widget.emptyIcon, message: widget.emptyMessage);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.header != null) widget.header!(_total),
        for (final item in _items) ...[
          widget.itemBuilder(context, item, _reload),
          if (!widget.cards) const ThinDivider(),
          if (widget.cards) const SizedBox(height: 8),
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
                      onPressed: _fetch,
                    ),
            ),
          ),
      ],
    );
  }
}

/// Seção recolhível dos formulários administrativos.
class FormSection extends StatelessWidget {
  const FormSection({
    super.key,
    required this.title,
    required this.children,
    this.initiallyExpanded = true,
    this.badge,
  });

  final String title;
  final List<Widget> children;
  final bool initiallyExpanded;
  final Widget? badge;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: context.eco.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: context.eco.line),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: initiallyExpanded,
          shape: const RoundedRectangleBorder(),
          collapsedShape: const RoundedRectangleBorder(),
          iconColor: context.eco.ink,
          collapsedIconColor: context.eco.ink,
          tilePadding: const EdgeInsets.symmetric(horizontal: 16),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
          title: Row(
            children: [
              Flexible(child: Text(title, style: AppText.listTitle)),
              if (badge != null) ...[const SizedBox(width: 8), badge!],
            ],
          ),
          children: children,
        ),
      ),
    );
  }
}

/// Selo pequeno com ícone + texto (status, "Corrigido", "Possível duplicado").
class TagChip extends StatelessWidget {
  const TagChip({
    super.key,
    required this.label,
    this.icon,
    this.color,
    this.onTap,
  });

  final String label;
  final IconData? icon;
  final Color? color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final color = this.color ?? context.eco.primary;
    final chip = Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: AppText.small.copyWith(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
    if (onTap == null) return chip;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: chip,
    );
  }
}

/// Cor do status de um ponto (sempre acompanhada de texto).
Color pointStatusColor(BuildContext context, String status) => switch (status) {
  'active' => context.eco.primary,
  'pending' => context.eco.muted,
  'rejected' => context.eco.danger,
  _ => context.eco.ink,
};

IconData pointStatusIcon(String status) => switch (status) {
  'active' => PhosphorIconsBold.checkCircle,
  'pending' => PhosphorIconsRegular.clock,
  'rejected' => PhosphorIconsBold.xCircle,
  _ => PhosphorIconsRegular.prohibit,
};

/// Campo de texto simples de painel (motivo, explicação).
Future<String?> askText(
  BuildContext context, {
  required String title,
  required String label,
  String? hint,
  String confirmLabel = 'Confirmar',
  bool destructive = false,
  int minLength = 5,
}) async {
  final controller = TextEditingController();
  String? error;
  final result = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => StatefulBuilder(
      builder: (context, setSheet) => Padding(
        padding: EdgeInsets.fromLTRB(
          24,
          0,
          24,
          24 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: ContentWidth(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title, style: AppText.listTitle),
              const SizedBox(height: 12),
              Text(label, style: AppText.label),
              const SizedBox(height: 6),
              TextField(
                controller: controller,
                autofocus: true,
                minLines: 3,
                maxLines: 6,
                maxLength: 500,
                decoration: InputDecoration(
                  hintText: hint,
                  errorText: error,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(20),
                    borderSide: const BorderSide(width: 2),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              PillButton(
                label: confirmLabel,
                variant: destructive ? PillVariant.danger : PillVariant.primary,
                onPressed: () {
                  if (controller.text.trim().length < minLength) {
                    setSheet(
                      () => error = 'Escreva ao menos $minLength caracteres.',
                    );
                    return;
                  }
                  Navigator.of(context).pop(controller.text.trim());
                },
              ),
            ],
          ),
        ),
      ),
    ),
  );
  controller.dispose();
  return result;
}
