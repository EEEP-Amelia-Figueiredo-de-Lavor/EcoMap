import 'package:flutter/material.dart';

import '../../core/theme/eco_icons.dart';

import '../theme/app_colors.dart';
import '../theme/app_dimens.dart';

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
    final Widget icon = iconKey == 'glass'
        ? Image.asset(
            'assets/images/icone-vidro.png',
            width: iconSize,
            height: iconSize,
            color: AppColors.onColor,
            colorBlendMode: BlendMode.srcIn,
          )
        : Icon(
            CategoryIcons.icon(iconKey),
            size: iconSize,
            color: AppColors.onColor,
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
              shape: BoxShape.circle,
              border: selected
                  ? Border.all(color: AppColors.primary, width: 4)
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
                  color: AppColors.primary,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.card, width: 2),
                ),
                child: Icon(
                  PhosphorIconsBold.check,
                  size: size * 0.24,
                  color: AppColors.onPrimary,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
