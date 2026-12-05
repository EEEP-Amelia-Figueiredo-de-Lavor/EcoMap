import 'package:flutter/widgets.dart';

import 'app_colors.dart';

/// Tipografia do design (seção 3): Lilita One para títulos e botões, Roboto
/// para textos. Tamanhos convertidos do Canva (x0,44).
class AppText {
  const AppText._();

  static const display = 'LilitaOne';
  static const body = 'Roboto';

  static const loginTitle = TextStyle(
    fontFamily: display,
    fontSize: 44,
    height: 1.05,
    color: AppColors.textPrimary,
  );

  static const screenTitle = TextStyle(
    fontFamily: display,
    fontSize: 34,
    height: 1.05,
    color: AppColors.textPrimary,
  );

  static const sectionTitle = TextStyle(
    fontFamily: display,
    fontSize: 25,
    height: 1.1,
    color: AppColors.textPrimary,
  );

  static const button = TextStyle(
    fontFamily: display,
    fontSize: 21,
    height: 1.1,
    letterSpacing: 0.3,
    color: AppColors.onPrimary,
  );

  static const buttonSmall = TextStyle(
    fontFamily: display,
    fontSize: 16,
    height: 1.1,
    letterSpacing: 0.3,
    color: AppColors.onPrimary,
  );

  static const categoryName = TextStyle(
    fontFamily: display,
    fontSize: 20,
    height: 1.1,
    color: AppColors.textPrimary,
  );

  static const listTitle = TextStyle(
    fontFamily: display,
    fontSize: 19,
    height: 1.15,
    color: AppColors.textPrimary,
  );

  static const pointName = TextStyle(
    fontFamily: body,
    fontSize: 21,
    height: 1.2,
    color: AppColors.textBody,
  );

  static const label = TextStyle(
    fontFamily: body,
    fontSize: 15,
    height: 1.3,
    color: AppColors.textPrimary,
  );

  static const bodyText = TextStyle(
    fontFamily: body,
    fontSize: 15,
    height: 1.4,
    color: AppColors.textBody,
  );

  static const reading = TextStyle(
    fontFamily: body,
    fontSize: 16,
    height: 1.5,
    color: AppColors.textBody,
  );

  static const small = TextStyle(
    fontFamily: body,
    fontSize: 13,
    height: 1.35,
    color: AppColors.textBody,
  );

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
