import 'package:flutter/widgets.dart';

/// Tokens de cor do design (docs/design/README.md, seção 2).
/// Nenhuma tela usa cor fixa fora daqui.
class AppColors {
  const AppColors._();

  static const background = Color(0xFFE1FFC9);
  static const surface = Color(0xFFF4FFEB);
  static const primary = Color(0xFF005909);
  static const onPrimary = Color(0xFFE1FFC9);
  static const link = Color(0xFF099F13);
  static const textPrimary = Color(0xFF000000);
  static const textBody = Color(0xFF191919);
  static const iconMuted = Color(0xFF4B4B4B);
  static const close = Color(0xFFFF0000);
  static const markerCenter = Color(0xFFFFCE93);
  static const card = Color(0xFFFFFFFF);
  static const secondaryAction = Color(0xFF6CC823);

  /// Texto branco sobre os círculos coloridos (ícones de traço branco).
  static const onColor = Color(0xFFFFFFFF);

  /// Pontos existentes em cinza no mapa da revisão de aprovação (seção 8.3).
  static const markerMuted = Color(0xFF9E9E9E);

  /// Divisórias finas entre itens de lista.
  static const divider = Color(0x1F000000);

  /// Converte `#RRGGBB` vindo da API; valor inválido cai na cor primária.
  static Color fromHex(String? hex) {
    if (hex == null) return primary;
    final clean = hex.replaceFirst('#', '');
    if (clean.length != 6) return primary;
    final value = int.tryParse(clean, radix: 16);
    if (value == null) return primary;
    return Color(0xFF000000 | value);
  }

  static String toHex(Color color) {
    final v = color.toARGB32() & 0xFFFFFF;
    return '#${v.toRadixString(16).padLeft(6, '0').toUpperCase()}';
  }
}
