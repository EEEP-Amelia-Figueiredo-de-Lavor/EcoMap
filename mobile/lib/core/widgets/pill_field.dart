import 'package:flutter/services.dart';
import 'package:flutter/material.dart';

import '../../core/theme/eco_icons.dart';

import '../theme/app_colors.dart';
import '../theme/app_text.dart';

/// Campo em pílula com o rótulo acima ("Digite sua senha:").
/// Campos de senha têm o botão de mostrar/ocultar.
class PillField extends StatefulWidget {
  const PillField({
    super.key,
    required this.label,
    this.controller,
    this.errorText,
    this.hint,
    this.password = false,
    this.keyboardType,
    this.textInputAction,
    this.inputFormatters,
    this.onSubmitted,
    this.onChanged,
    this.autofillHints,
    this.maxLines = 1,
    this.minLines,
    this.maxLength,
    this.enabled = true,
    this.autofocus = false,
    this.prefixIcon,
    this.helper,
    this.textCapitalization = TextCapitalization.none,
    this.fieldKey,
  });

  final String label;
  final TextEditingController? controller;
  final String? errorText;
  final String? hint;
  final bool password;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final List<TextInputFormatter>? inputFormatters;
  final ValueChanged<String>? onSubmitted;
  final ValueChanged<String>? onChanged;
  final Iterable<String>? autofillHints;
  final int maxLines;
  final int? minLines;
  final int? maxLength;
  final bool enabled;
  final bool autofocus;
  final IconData? prefixIcon;
  final Widget? helper;
  final TextCapitalization textCapitalization;
  final Key? fieldKey;

  @override
  State<PillField> createState() => _PillFieldState();
}

class _PillFieldState extends State<PillField> {
  bool _obscured = true;

  @override
  Widget build(BuildContext context) {
    final multiline = widget.maxLines > 1 || (widget.minLines ?? 1) > 1;
    final radius = multiline ? 24.0 : 40.0;
    OutlineInputBorder border(Color c, [double w = 2]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(radius),
      borderSide: BorderSide(color: c, width: w),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 6, left: 2),
          child: Text(widget.label, style: AppText.label),
        ),
        TextField(
          key: widget.fieldKey,
          controller: widget.controller,
          obscureText: widget.password && _obscured,
          enableSuggestions: !widget.password,
          autocorrect: !widget.password,
          keyboardType: widget.keyboardType,
          textInputAction: widget.textInputAction,
          inputFormatters: widget.inputFormatters,
          onSubmitted: widget.onSubmitted,
          onChanged: widget.onChanged,
          autofillHints: widget.autofillHints,
          maxLines: widget.password ? 1 : widget.maxLines,
          minLines: widget.minLines,
          maxLength: widget.maxLength,
          enabled: widget.enabled,
          autofocus: widget.autofocus,
          textCapitalization: widget.textCapitalization,
          style: AppText.bodyText.copyWith(color: AppColors.textPrimary),
          decoration: InputDecoration(
            hintText: widget.hint,
            errorText: widget.errorText,
            counterText: '',
            border: border(AppColors.textPrimary),
            enabledBorder: border(AppColors.textPrimary),
            focusedBorder: border(AppColors.primary, 2.5),
            errorBorder: border(AppColors.close),
            focusedErrorBorder: border(AppColors.close, 2.5),
            disabledBorder: border(AppColors.iconMuted, 1.5),
            prefixIcon: widget.prefixIcon == null
                ? null
                : Padding(
                    padding: const EdgeInsets.only(left: 14, right: 6),
                    child: Icon(
                      widget.prefixIcon,
                      color: AppColors.iconMuted,
                      size: 24,
                    ),
                  ),
            suffixIcon: widget.password
                ? IconButton(
                    tooltip: _obscured ? 'Mostrar senha' : 'Ocultar senha',
                    onPressed: () => setState(() => _obscured = !_obscured),
                    icon: Icon(
                      _obscured
                          ? PhosphorIconsRegular.eye
                          : PhosphorIconsRegular.eyeSlash,
                      color: AppColors.iconMuted,
                    ),
                  )
                : null,
          ),
        ),
        if (widget.helper != null) ...[
          const SizedBox(height: 8),
          widget.helper!,
        ],
      ],
    );
  }
}

/// Campo de busca em pílula, com a lupa à esquerda (tela "Tipos aceitos").
class SearchPill extends StatelessWidget {
  const SearchPill({
    super.key,
    this.controller,
    this.onChanged,
    this.onSubmitted,
    this.hint = 'Buscar',
    this.autofocus = false,
  });

  final TextEditingController? controller;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final String hint;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      autofocus: autofocus,
      textInputAction: TextInputAction.search,
      style: AppText.bodyText.copyWith(color: AppColors.textPrimary),
      decoration: InputDecoration(
        hintText: hint,
        prefixIcon: const Padding(
          padding: EdgeInsets.only(left: 12, right: 4),
          child: Icon(
            PhosphorIconsRegular.magnifyingGlass,
            color: AppColors.iconMuted,
            size: 26,
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(40),
          borderSide: const BorderSide(
            color: AppColors.textPrimary,
            width: 1.5,
          ),
        ),
      ),
    );
  }
}
