import 'package:flutter/material.dart';

import 'app_text.dart';

/// Cores do tema atual (claro ou escuro). Use `context.eco.<cor>`.
/// Contraste conferido para WCAG AA (texto ≥ 4,5:1).
@immutable
class EcoPalette extends ThemeExtension<EcoPalette> {
  const EcoPalette({
    required this.brightness,
    required this.bg,
    required this.surface,
    required this.card,
    required this.ink,
    required this.muted,
    required this.line,
    required this.primary,
    required this.onPrimary,
    required this.primarySoft,
    required this.link,
    required this.danger,
    required this.ctaBorder,
  });

  final Brightness brightness;

  /// Fundo das telas.
  final Color bg;

  /// Áreas de apoio (painéis, mapa carregando).
  final Color surface;

  /// Cartões e campos.
  final Color card;

  /// Texto principal.
  final Color ink;

  /// Texto secundário e ícones discretos.
  final Color muted;

  /// Bordas finas e divisórias.
  final Color line;

  final Color primary;
  final Color onPrimary;

  /// Fundo suave da cor primária (aviso, item selecionado).
  final Color primarySoft;

  final Color link;
  final Color danger;

  /// Borda forte, só no botão principal (marca do EcoMap).
  final Color ctaBorder;

  bool get isDark => brightness == Brightness.dark;

  /// Versão B, claro: papel quente, tinta verde-escura, acento de placa.
  static const light = EcoPalette(
    brightness: Brightness.light,
    bg: Color(0xFFF7F5EF),
    surface: Color(0xFFEFECE4),
    card: Color(0xFFFFFFFF),
    ink: Color(0xFF14201A), // 15,4:1
    muted: Color(0xFF55605A), // 6,0:1
    line: Color(0xFFDDD8CC),
    primary: Color(0xFF0E7A43), // 5,0:1 no papel
    onPrimary: Color(0xFFFFFFFF), // 5,4:1
    primarySoft: Color(0xFFDCEFE3),
    link: Color(0xFF0E7A43),
    danger: Color(0xFFA8321C), // 6,1:1
    ctaBorder: Color(0xFF0E7A43),
  );

  /// Versão B, escuro: grafite azulado, acento verde-claro.
  static const dark = EcoPalette(
    brightness: Brightness.dark,
    bg: Color(0xFF12181A),
    surface: Color(0xFF182023),
    card: Color(0xFF1C2427),
    ink: Color(0xFFEDEAE1), // 14,9:1
    muted: Color(0xFFA9B0AA), // 8,0:1
    line: Color(0xFF2C3538),
    primary: Color(0xFF5FD08F), // 9,3:1
    onPrimary: Color(0xFF0B2416),
    primarySoft: Color(0xFF1D3A2B),
    link: Color(0xFF5FD08F),
    danger: Color(0xFFF0A493),
    ctaBorder: Color(0xFF5FD08F),
  );

  @override
  EcoPalette copyWith() => this;

  @override
  EcoPalette lerp(EcoPalette? other, double t) =>
      t < 0.5 ? this : (other ?? this);
}

extension EcoContext on BuildContext {
  EcoPalette get eco => Theme.of(this).extension<EcoPalette>()!;

  /// Estilos de texto com cor que acompanha o tema (claro/escuro).
  TextStyle get mutedText => AppText.muted.copyWith(color: eco.muted);
  TextStyle get errorText => AppText.error.copyWith(color: eco.danger);
  TextStyle get linkText => AppText.link.copyWith(color: eco.link);
}

/// Cor do ícone sobre uma cor de categoria: escuro ou branco, o que tiver
/// mais contraste (amarelo, verde, azul e vermelho pedem ícone escuro).
Color onCategory(Color c) {
  const darkIcon = Color(0xFF1A1A1A);
  final l = c.computeLuminance();
  final withDark = (l + 0.05) / (darkIcon.computeLuminance() + 0.05);
  final withWhite = 1.05 / (l + 0.05);
  return withDark >= withWhite ? darkIcon : const Color(0xFFFFFFFF);
}
