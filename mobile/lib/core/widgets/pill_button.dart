import 'package:flutter/material.dart';

import '../theme/app_dimens.dart';
import '../theme/app_text.dart';
import '../theme/palette.dart';

enum PillVariant { primary, outline, danger, dangerOutline, secondary }

/// Botão em pílula com borda preta e texto em Lilita One caixa alta.
class PillButton extends StatelessWidget {
  const PillButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = PillVariant.primary,
    this.loading = false,
    this.compact = false,
    this.expand = false,
    this.icon,
    this.uppercase = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final PillVariant variant;
  final bool loading;
  final bool compact;
  final bool expand;
  final IconData? icon;
  final bool uppercase;

  @override
  Widget build(BuildContext context) {
    final p = context.eco;
    // Versão B: placas retangulares; o principal em caixa alta espaçada.
    final strong = variant == PillVariant.primary && !compact;
    final (bg, fg, border, borderWidth) = switch (variant) {
      PillVariant.primary => (p.primary, p.onPrimary, p.primary, 0.0),
      PillVariant.secondary => (p.primarySoft, p.ink, p.primarySoft, 0.0),
      PillVariant.outline => (p.card, p.ink, p.line, 1.0),
      PillVariant.danger => (
        p.danger,
        p.isDark ? const Color(0xFF3A0B08) : const Color(0xFFFFFFFF),
        p.danger,
        0.0,
      ),
      PillVariant.dangerOutline => (p.card, p.danger, p.danger, 1.0),
    };
    final textStyle = (strong ? AppText.button : AppText.buttonSmall).copyWith(
      color: fg,
      letterSpacing: strong ? 1.2 : null,
    );
    final enabled = onPressed != null && !loading;
    final text = uppercase && strong ? label.toUpperCase() : label;

    final child = loading
        ? SizedBox(
            width: compact ? 18 : 22,
            height: compact ? 18 : 22,
            child: CircularProgressIndicator(strokeWidth: 2.5, color: fg),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: compact ? 18 : 22, color: fg),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: Text(
                  text,
                  style: textStyle,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          );

    final button = Semantics(
      button: true,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: enabled ? bg : bg.withValues(alpha: 0.55),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: borderWidth == 0
              ? BorderSide.none
              : BorderSide(color: border, width: borderWidth),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: enabled ? onPressed : null,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: compact ? AppDimens.minTouch : 56,
              minWidth: compact ? 96 : 180,
            ),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: compact ? 18 : 28,
                vertical: compact ? 8 : 12,
              ),
              child: Center(widthFactor: 1, child: child),
            ),
          ),
        ),
      ),
    );
    return expand ? SizedBox(width: double.infinity, child: button) : button;
  }
}

/// Pílula pequena de filtro/seleção (filtros de conteúdo, abas, dias).
class ChoicePill extends StatelessWidget {
  const ChoicePill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final p = context.eco;
    final fg = selected ? p.bg : p.ink;
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? p.ink : p.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(color: selected ? p.ink : p.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 16, color: fg),
                    const SizedBox(width: 6),
                  ],
                  Text(
                    label,
                    style: AppText.label.copyWith(
                      color: fg,
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
