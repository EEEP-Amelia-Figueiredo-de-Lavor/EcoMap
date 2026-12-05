import 'package:flutter/services.dart';

/// Máscara `000.000.000-00` enquanto digita.
class CpfInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    final limited = digits.length > 11 ? digits.substring(0, 11) : digits;
    final text = formatCpf(limited);
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}

String formatCpf(String digits) {
  final b = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i == 3 || i == 6) b.write('.');
    if (i == 9) b.write('-');
    b.write(digits[i]);
  }
  return b.toString();
}

/// Telefone: só dígitos, parênteses, espaço, + e - (regra do backend).
class PhoneInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final filtered = newValue.text.replaceAll(RegExp(r'[^0-9()+\-\s]'), '');
    if (filtered == newValue.text) return newValue;
    return TextEditingValue(
      text: filtered,
      selection: TextSelection.collapsed(offset: filtered.length),
    );
  }
}

/// Login por "E-mail ou CPF": 11 dígitos (com ou sem máscara) = CPF.
bool looksLikeCpf(String input) {
  final trimmed = input.trim();
  if (trimmed.contains('@')) return false;
  final digits = trimmed.replaceAll(RegExp(r'[.\-\s]'), '');
  return RegExp(r'^\d{11}$').hasMatch(digits);
}

/// Validação dos dígitos verificadores do CPF (a mesma do backend).
bool isValidCpf(String input) {
  final d = input.replaceAll(RegExp(r'\D'), '');
  if (d.length != 11 || RegExp(r'^(\d)\1{10}$').hasMatch(d)) return false;
  for (var t = 9; t < 11; t++) {
    var sum = 0;
    for (var i = 0; i < t; i++) {
      sum += int.parse(d[i]) * (t + 1 - i);
    }
    final check = ((10 * sum) % 11) % 10;
    if (int.parse(d[t]) != check) return false;
  }
  return true;
}

/// Horário "HH:MM" enquanto digita.
class TimeInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    var digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    if (digits.length > 4) digits = digits.substring(0, 4);
    final text = digits.length > 2
        ? '${digits.substring(0, 2)}:${digits.substring(2)}'
        : digits;
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}
