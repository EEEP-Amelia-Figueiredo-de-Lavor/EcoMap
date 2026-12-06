import 'package:flutter/material.dart';

import 'app_dimens.dart';
import 'app_text.dart';
import 'palette.dart';

/// Tema do app em claro e escuro, montado a partir da [EcoPalette].
/// Versão B: cantos de placa (raio 12), sem pílulas; bordas finas.
class AppTheme {
  const AppTheme._();

  static ThemeData light() => build(EcoPalette.light);
  static ThemeData dark() => build(EcoPalette.dark);

  static ThemeData build(EcoPalette p) {
    final scheme = ColorScheme(
      brightness: p.brightness,
      primary: p.primary,
      onPrimary: p.onPrimary,
      secondary: p.primary,
      onSecondary: p.onPrimary,
      error: p.danger,
      onError: p.isDark ? const Color(0xFF3A0B08) : Colors.white,
      surface: p.bg,
      onSurface: p.ink,
      onSurfaceVariant: p.muted,
      surfaceContainerHighest: p.surface,
      outline: p.line,
      outlineVariant: p.line,
    );

    final pill = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: BorderSide(color: p.line),
    );

    OutlineInputBorder field(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: color, width: width),
        );

    final base = ThemeData(
      useMaterial3: true,
      brightness: p.brightness,
      colorScheme: scheme,
      fontFamily: AppText.body,
    );

    return base.copyWith(
      extensions: [p],
      scaffoldBackgroundColor: p.bg,
      canvasColor: p.bg,
      dividerColor: p.line,
      splashFactory: InkRipple.splashFactory,
      textTheme: base.textTheme.apply(bodyColor: p.ink, displayColor: p.ink),
      iconTheme: IconThemeData(color: p.ink),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: p.primary,
        selectionColor: p.primary.withValues(alpha: 0.3),
        selectionHandleColor: p.primary,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.card,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 20,
          vertical: 14,
        ),
        hintStyle: AppText.bodyText.copyWith(color: p.muted),
        errorStyle: AppText.error.copyWith(color: p.danger),
        errorMaxLines: 3,
        border: field(p.line),
        enabledBorder: field(p.line),
        focusedBorder: field(p.primary, 2),
        errorBorder: field(p.danger),
        focusedErrorBorder: field(p.danger, 2),
        disabledBorder: field(p.line),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: p.primary,
          foregroundColor: p.onPrimary,
          minimumSize: const Size(AppDimens.minTouch, AppDimens.minTouch),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: AppText.buttonSmall,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: p.ink,
          backgroundColor: p.card,
          minimumSize: const Size(AppDimens.minTouch, AppDimens.minTouch),
          shape: pill,
          side: BorderSide(color: p.line),
          textStyle: AppText.label,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: p.link,
          minimumSize: const Size(AppDimens.minTouch, AppDimens.minTouch),
          textStyle: AppText.label.copyWith(fontWeight: FontWeight.w600),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: p.ink,
          minimumSize: const Size(AppDimens.minTouch, AppDimens.minTouch),
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        side: BorderSide(color: p.muted, width: 2),
        fillColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.selected) ? p.primary : p.card,
        ),
        checkColor: WidgetStatePropertyAll(p.onPrimary),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.selected) ? p.onPrimary : p.muted,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.selected) ? p.primary : p.card,
        ),
        trackOutlineColor: WidgetStatePropertyAll(p.line),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: p.primary),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: p.ink,
        contentTextStyle: AppText.bodyText.copyWith(color: p.bg),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: p.card,
        surfaceTintColor: p.card,
        showDragHandle: true,
        modalBackgroundColor: p.card,
        dragHandleColor: p.muted,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: p.card,
        surfaceTintColor: p.card,
        titleTextStyle: AppText.sectionTitle.copyWith(color: p.ink),
        contentTextStyle: AppText.bodyText.copyWith(color: p.ink),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: p.card,
        surfaceTintColor: p.card,
        textStyle: AppText.bodyText.copyWith(color: p.ink),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: p.line),
        ),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: p.ink,
          borderRadius: BorderRadius.circular(8),
        ),
        textStyle: AppText.small.copyWith(color: p.bg),
      ),
    );
  }
}
