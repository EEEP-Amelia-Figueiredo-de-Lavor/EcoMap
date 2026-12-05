/// Datas em português, no fuso do aparelho.
class Dates {
  const Dates._();

  static DateTime? parse(dynamic value) =>
      value is String ? DateTime.tryParse(value)?.toLocal() : null;

  static String _two(int v) => v.toString().padLeft(2, '0');

  static String date(DateTime? d) =>
      d == null ? '' : '${_two(d.day)}/${_two(d.month)}/${d.year}';

  static String dateTime(DateTime? d) =>
      d == null ? '' : '${date(d)} às ${_two(d.hour)}:${_two(d.minute)}';

  static String time(DateTime? d) =>
      d == null ? '' : '${_two(d.hour)}:${_two(d.minute)}';

  /// "há 3 dias", "há 2 horas", "agora mesmo".
  static String relative(DateTime? d, {DateTime? now}) {
    if (d == null) return '';
    final diff = (now ?? DateTime.now()).difference(d);
    if (diff.inMinutes < 1) return 'agora mesmo';
    if (diff.inMinutes < 60) {
      return 'há ${_plural(diff.inMinutes, 'minuto', 'minutos')}';
    }
    if (diff.inHours < 24) {
      return 'há ${_plural(diff.inHours, 'hora', 'horas')}';
    }
    if (diff.inDays < 30) return 'há ${_plural(diff.inDays, 'dia', 'dias')}';
    if (diff.inDays < 365) {
      final months = diff.inDays ~/ 30;
      return 'há ${_plural(months, 'mês', 'meses')}';
    }
    final years = diff.inDays ~/ 365;
    return 'há ${_plural(years, 'ano', 'anos')}';
  }

  static String _plural(int n, String one, String many) =>
      '$n ${n == 1 ? one : many}';

  static const weekdays = [
    'Domingo',
    'Segunda',
    'Terça',
    'Quarta',
    'Quinta',
    'Sexta',
    'Sábado',
  ];

  static const weekdaysShort = [
    'Dom',
    'Seg',
    'Ter',
    'Qua',
    'Qui',
    'Sex',
    'Sáb',
  ];
}
