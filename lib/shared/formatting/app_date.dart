/// Fechas en español sin depender de `intl`.
abstract final class AppDate {
  static const _months = [
    'ene',
    'feb',
    'mar',
    'abr',
    'may',
    'jun',
    'jul',
    'ago',
    'sep',
    'oct',
    'nov',
    'dic',
  ];

  static const _monthsLong = [
    'enero',
    'febrero',
    'marzo',
    'abril',
    'mayo',
    'junio',
    'julio',
    'agosto',
    'septiembre',
    'octubre',
    'noviembre',
    'diciembre',
  ];

  /// `7 dic 2026`.
  static String short(DateTime date) {
    final local = date.toLocal();
    return '${local.day} ${_months[local.month - 1]} ${local.year}';
  }

  /// `7 dic 2026, 14:05`.
  static String withTime(DateTime date) {
    final local = date.toLocal();
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    return '${short(local)}, $hh:$mm';
  }

  /// Fecha de la API (`2026-12-07` o ISO completa) en formato corto; el
  /// texto original si no se puede leer.
  static String fromApi(String? raw) {
    if (raw == null || raw.isEmpty) return '';
    final date = DateTime.tryParse(raw);
    if (date == null) return raw;
    // Una fecha sin hora no se convierte a la zona local.
    return raw.length <= 10
        ? '${date.day} ${_months[date.month - 1]} ${date.year}'
        : short(date);
  }

  /// Etiqueta corta de un periodo `2026-11` → `nov`, `2026-11-23` → `23`.
  static String periodLabel(String period) {
    final parts = period.split('-');
    if (parts.length == 2) {
      final month = int.tryParse(parts[1]);
      if (month != null && month >= 1 && month <= 12) return _months[month - 1];
    }
    if (parts.length == 3) return parts[2].replaceFirst(RegExp('^0'), '');
    return period;
  }

  /// `noviembre 2026` a partir de `2026-11`.
  static String monthName(String period) {
    final parts = period.split('-');
    final month = parts.length >= 2 ? int.tryParse(parts[1]) : null;
    if (month == null || month < 1 || month > 12) return period;
    return '${_monthsLong[month - 1]} ${parts[0]}';
  }
}
