/// Lectura tolerante de campos JSON de la API.
///
/// Los campos obligatorios lanzan [FormatException]; `ApiResponse.parse` la
/// convierte en `INVALID_RESPONSE`.
abstract final class JsonRead {
  /// Texto obligatorio no vacío.
  static String requiredText(Map json, String key) {
    final value = text(json[key]);
    if (value == null) throw FormatException('Falta «$key».');
    return value;
  }

  /// Texto opcional: `null` si falta o está vacío.
  static String? text(Object? value) {
    if (value == null) return null;
    final result = value.toString().trim();
    return result.isEmpty ? null : result;
  }

  /// Monto en centavos (redondeado). `fallback` si falta.
  static int cents(Object? value, {int fallback = 0}) {
    final number = _number(value);
    return number == null ? fallback : (number * 100).round();
  }

  /// Cantidad en centésimas (redondeada).
  static int hundredths(Object? value, {int fallback = 0}) =>
      cents(value, fallback: fallback);

  static int integer(Object? value, {int fallback = 0}) {
    final number = _number(value);
    return number == null ? fallback : number.round();
  }

  static double? decimal(Object? value) => _number(value)?.toDouble();

  static bool boolean(Object? value, {bool fallback = false}) {
    if (value is bool) return value;
    if (value is num) return value != 0;
    if (value is String) {
      if (value == 'true' || value == '1') return true;
      if (value == 'false' || value == '0') return false;
    }
    return fallback;
  }

  static DateTime? date(Object? value) {
    final raw = text(value);
    return raw == null ? null : DateTime.tryParse(raw);
  }

  static List<Map<String, dynamic>> objects(Object? value) {
    if (value is! List) return const [];
    return value.whereType<Map<String, dynamic>>().toList();
  }

  static num? _number(Object? value) {
    if (value is num) return value.isFinite ? value : null;
    if (value is String) return num.tryParse(value.trim());
    return null;
  }
}
