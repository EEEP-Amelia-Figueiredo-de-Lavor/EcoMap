import 'package:flutter/material.dart';

import '../../core/theme/eco_icons.dart';

import '../theme/app_text.dart';
import '../theme/palette.dart';

/// Regras de senha do backend: mínimo de 8 (cidadão) ou 12 (administrador)
/// caracteres, com letras e números. Senhas vazadas são recusadas pelo servidor.
class PasswordPolicy {
  const PasswordPolicy._();

  static bool longEnough(String value, int min) => value.length >= min;
  static bool lettersAndNumbers(String value) =>
      RegExp(r'\p{L}', unicode: true).hasMatch(value) &&
      RegExp(r'\d').hasMatch(value);

  static bool valid(String value, int min) =>
      longEnough(value, min) && lettersAndNumbers(value);
}

/// Lista de requisitos marcada enquanto a pessoa digita.
class PasswordRequirements extends StatelessWidget {
  const PasswordRequirements({
    super.key,
    required this.controller,
    this.minLength = 8,
  });

  final TextEditingController controller;
  final int minLength;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        final text = value.text;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Item(
              ok: PasswordPolicy.longEnough(text, minLength),
              label: '$minLength caracteres ou mais',
            ),
            _Item(
              ok: PasswordPolicy.lettersAndNumbers(text),
              label: 'letras e números',
            ),
          ],
        );
      },
    );
  }
}

class _Item extends StatelessWidget {
  const _Item({required this.ok, required this.label});

  final bool ok;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$label: ${ok ? 'atendido' : 'pendente'}',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.only(top: 4, left: 4),
        child: Row(
          children: [
            Icon(
              ok ? PhosphorIconsBold.checkCircle : PhosphorIconsRegular.circle,
              size: 18,
              color: ok ? context.eco.primary : context.eco.muted,
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: AppText.small.copyWith(
                color: ok ? context.eco.primary : context.eco.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
