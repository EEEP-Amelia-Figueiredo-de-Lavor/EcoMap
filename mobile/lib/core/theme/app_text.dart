import 'package:flutter/widgets.dart';

import 'app_colors.dart';

/// Tipografia do design (seção 3): Lilita One para títulos e botões, Roboto
/// para textos. Versão B: Barlow Semi Condensed (títulos, botões) e Barlow
/// (textos), com cara de placa de sinalização. Antes, versão A: Lilita só em títulos de tela e no botão principal;
/// as cores dos textos vêm do tema (claro ou escuro). Tamanhos convertidos do Canva (x0,44).
class AppText {
  const AppText._();

  static const display = 'BarlowSemiCondensed';
  static const body = 'Barlow';

  static const loginTitle = TextStyle(
    fontFamily: display,
    fontSize: 44,
    height: 1.05,
  );

  static const screenTitle = TextStyle(
    fontFamily: display,
    fontWeight: FontWeight.w700,
    fontSize: 30,
    height: 1.05,
  );

  static const sectionTitle = TextStyle(
    fontFamily: body,
    fontSize: 20,
    fontWeight: FontWeight.w700,
    height: 1.2,
  );

  static const button = TextStyle(
    fontFamily: display,
    fontWeight: FontWeight.w600,
    fontSize: 18,
    height: 1.1,
    letterSpacing: 0.3,
    color: AppColors.onPrimary,
  );

  static const buttonSmall = TextStyle(
    fontFamily: body,
    fontSize: 15,
    fontWeight: FontWeight.w600,
    height: 1.2,
    color: AppColors.onPrimary,
  );

  static const categoryName = TextStyle(
    fontFamily: body,
    fontSize: 16,
    fontWeight: FontWeight.w600,
    height: 1.2,
  );

  static const listTitle = TextStyle(
    fontFamily: display,
    fontSize: 19,
    fontWeight: FontWeight.w600,
    height: 1.3,
  );

  static const pointName = TextStyle(
    fontFamily: body,
    fontSize: 21,
    height: 1.2,
  );

  static const label = TextStyle(fontFamily: body, fontSize: 15, height: 1.3);

  static const bodyText = TextStyle(
    fontFamily: body,
    fontSize: 15,
    height: 1.4,
  );

  static const reading = TextStyle(fontFamily: body, fontSize: 16, height: 1.5);

  static const small = TextStyle(fontFamily: body, fontSize: 13, height: 1.35);

  static const muted = TextStyle(
    fontFamily: body,
    fontSize: 13,
    height: 1.35,
    color: AppColors.iconMuted,
  );

  static const link = TextStyle(
    fontFamily: body,
    fontSize: 15,
    height: 1.3,
    color: AppColors.link,
  );

  static const error = TextStyle(
    fontFamily: body,
    fontSize: 13,
    height: 1.3,
    color: AppColors.close,
  );
}

/// Rótulos em caixa alta espaçada (estilo placa): seções e metadados.
class SignText {
  const SignText._();

  static const label = TextStyle(
    fontFamily: AppText.display,
    fontWeight: FontWeight.w600,
    fontSize: 13,
    letterSpacing: 1.1,
    height: 1.2,
  );
}
