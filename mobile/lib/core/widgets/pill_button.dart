import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_dimens.dart';
import '../theme/app_text.dart';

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
    final (bg, fg, border) = switch (variant) {
      PillVariant.primary => (
        AppColors.primary,
        AppColors.onPrimary,
        AppColors.textPrimary,
      ),
      PillVariant.secondary => (
        AppColors.secondaryAction,
        AppColors.onColor,
        AppColors.textPrimary,
      ),
      PillVariant.outline => (
        AppColors.card,
        AppColors.textPrimary,
        AppColors.textPrimary,
      ),
      PillVariant.danger => (
        AppColors.close,
        AppColors.onColor,
        AppColors.textPrimary,
      ),
      PillVariant.dangerOutline => (
        AppColors.card,
        AppColors.close,
        AppColors.close,
      ),
    };
    final textStyle = (compact ? AppText.buttonSmall : AppText.button).copyWith(
      color: fg,
    );
    final enabled = onPressed != null && !loading;
    final text = uppercase ? label.toUpperCase() : label;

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
        shape: StadiumBorder(
          side: BorderSide(color: border, width: AppDimens.borderWidth),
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
    final fg = selected ? AppColors.onPrimary : AppColors.textPrimary;
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? AppColors.primary : AppColors.card,
        shape: const StadiumBorder(
          side: BorderSide(color: AppColors.textPrimary, width: 1.5),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 40, minWidth: 48),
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
                      fontSize: 14,
                      fontWeight: selected ? FontWeight.w500 : null,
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
