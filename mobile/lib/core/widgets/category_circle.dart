import 'package:flutter/material.dart';

import '../../core/theme/eco_icons.dart';

import '../theme/app_dimens.dart';
import '../theme/palette.dart';

/// Ícone de traço branco de cada `icon_key` das categorias de resíduo.
/// Vidro usa o ícone exportado do design; os demais, o equivalente Phosphor.
class CategoryIcons {
  const CategoryIcons._();

  static const keys = [
    'paper',
    'metal',
    'glass',
    'plastic',
    'electronics',
    'organic',
    'wood',
    'battery',
    'oil',
    'medicine',
    'textile',
    'other',
  ];

  static const labels = {
    'paper': 'Papel',
    'metal': 'Metal',
    'glass': 'Vidro',
    'plastic': 'Plástico',
    'electronics': 'Eletrônicos',
    'organic': 'Orgânico',
    'wood': 'Madeira',
    'battery': 'Pilhas e baterias',
    'oil': 'Óleo',
    'medicine': 'Medicamentos',
    'textile': 'Tecidos',
    'other': 'Outros',
  };

  static IconData icon(String? key) => switch (key) {
    'paper' => PhosphorIconsRegular.newspaper,
    'metal' => PhosphorIconsRegular.cylinder,
    'glass' => PhosphorIconsRegular.wine,
    'plastic' => PhosphorIconsRegular.bag,
    'electronics' => PhosphorIconsRegular.batteryCharging,
    'organic' => PhosphorIconsRegular.orangeSlice,
    'wood' => PhosphorIconsRegular.log,
    'battery' => PhosphorIconsRegular.batteryFull,
    'oil' => PhosphorIconsRegular.drop,
    'medicine' => PhosphorIconsRegular.bandaids,
    'textile' => PhosphorIconsRegular.tShirt,
    _ => PhosphorIconsRegular.recycle,
  };
}

/// Círculo colorido da categoria com ícone branco (lista, indicador, seleção).
class CategoryCircle extends StatelessWidget {
  const CategoryCircle({
    super.key,
    required this.color,
    required this.iconKey,
    this.size = AppDimens.categoryCircle,
    this.selected = false,
    this.semanticLabel,
  });

  final Color color;
  final String? iconKey;
  final double size;
  final bool selected;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final iconSize = size * 0.56;
    // O PNG do vidro não tem transparência (vira um quadrado); usa o Phosphor.
    final Widget icon = Icon(
      CategoryIcons.icon(iconKey),
      size: iconSize,
      color: onCategory(color),
    );
    return Semantics(
      label: semanticLabel,
      selected: selected,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(size * 0.22),
              border: selected
                  ? Border.all(color: context.eco.ink, width: 3)
                  : null,
            ),
            alignment: Alignment.center,
            child: icon,
          ),
          if (selected)
            Positioned(
              right: -4,
              bottom: -4,
              child: Container(
                width: size * 0.42,
                height: size * 0.42,
                decoration: BoxDecoration(
                  color: context.eco.primary,
                  shape: BoxShape.circle,
                  border: Border.all(color: context.eco.card, width: 2),
                ),
                child: Icon(
                  PhosphorIconsBold.check,
                  size: size * 0.24,
                  color: context.eco.onPrimary,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
