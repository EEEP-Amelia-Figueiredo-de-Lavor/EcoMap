import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_dimens.dart';
import 'app_text.dart';

/// Tema único do app, montado só com os tokens do design.
class AppTheme {
  const AppTheme._();

  static ThemeData build() {
    const scheme = ColorScheme(
      brightness: Brightness.light,
      primary: AppColors.primary,
      onPrimary: AppColors.onPrimary,
      secondary: AppColors.secondaryAction,
      onSecondary: AppColors.onColor,
      error: AppColors.close,
      onError: AppColors.onColor,
      surface: AppColors.background,
      onSurface: AppColors.textBody,
      surfaceContainerHighest: AppColors.surface,
      outline: AppColors.textPrimary,
    );

    const pill = StadiumBorder(
      side: BorderSide(
        color: AppColors.textPrimary,
        width: AppDimens.borderWidth,
      ),
    );

    OutlineInputBorder field(Color color, [double width = 2]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(40),
          borderSide: BorderSide(color: color, width: width),
        );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      fontFamily: AppText.body,
      scaffoldBackgroundColor: AppColors.background,
      canvasColor: AppColors.background,
      dividerColor: AppColors.divider,
      splashFactory: InkRipple.splashFactory,
      textSelectionTheme: const TextSelectionThemeData(
        cursorColor: AppColors.primary,
        selectionColor: Color(0x55005909),
        selectionHandleColor: AppColors.primary,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.card,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 20,
          vertical: 14,
        ),
        hintStyle: AppText.muted.copyWith(fontSize: 15),
        errorStyle: AppText.error,
        errorMaxLines: 3,
        border: field(AppColors.textPrimary),
        enabledBorder: field(AppColors.textPrimary),
        focusedBorder: field(AppColors.primary, 2.5),
        errorBorder: field(AppColors.close),
        focusedErrorBorder: field(AppColors.close, 2.5),
        disabledBorder: field(AppColors.iconMuted, 1.5),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.onPrimary,
          disabledBackgroundColor: AppColors.iconMuted,
          disabledForegroundColor: AppColors.onPrimary,
          minimumSize: const Size(AppDimens.minTouch, AppDimens.minTouch),
          shape: pill,
          textStyle: AppText.button,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.textPrimary,
          backgroundColor: AppColors.card,
          minimumSize: const Size(AppDimens.minTouch, AppDimens.minTouch),
          shape: pill,
          side: const BorderSide(
            color: AppColors.textPrimary,
            width: AppDimens.borderWidth,
          ),
          textStyle: AppText.label,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.link,
          minimumSize: const Size(AppDimens.minTouch, AppDimens.minTouch),
          textStyle: AppText.link,
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        side: const BorderSide(color: AppColors.textPrimary, width: 2),
        fillColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? AppColors.primary
              : AppColors.card,
        ),
        checkColor: const WidgetStatePropertyAll(AppColors.onPrimary),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? AppColors.onPrimary
              : AppColors.iconMuted,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? AppColors.primary
              : AppColors.card,
        ),
        trackOutlineColor: const WidgetStatePropertyAll(AppColors.textPrimary),
      ),
      radioTheme: const RadioThemeData(
        fillColor: WidgetStatePropertyAll(AppColors.primary),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.primary,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.textBody,
        contentTextStyle: AppText.bodyText.copyWith(color: AppColors.card),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.card,
        surfaceTintColor: AppColors.card,
        showDragHandle: true,
        dragHandleColor: AppColors.iconMuted,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.card,
        surfaceTintColor: AppColors.card,
        titleTextStyle: AppText.listTitle,
        contentTextStyle: AppText.bodyText,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: AppColors.textPrimary, width: 2),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: AppColors.card,
        surfaceTintColor: AppColors.card,
        textStyle: AppText.bodyText,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.textPrimary, width: 1.5),
        ),
      ),
      dropdownMenuTheme: const DropdownMenuThemeData(
        textStyle: AppText.bodyText,
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: AppColors.textBody,
          borderRadius: BorderRadius.circular(8),
        ),
        textStyle: AppText.small.copyWith(color: AppColors.card),
      ),
      timePickerTheme: const TimePickerThemeData(
        backgroundColor: AppColors.card,
      ),
    );
  }
}
