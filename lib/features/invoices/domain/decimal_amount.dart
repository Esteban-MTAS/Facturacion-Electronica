/// Cantidades y montos con dos decimales, guardados como enteros.
///
/// Los montos se manejan en centavos y las cantidades en centésimas para que
/// el cálculo sea exacto (sin los errores de redondeo de `double`).
abstract final class DecimalAmount {
  /// Decimales admitidos en cantidades y montos.
  static const decimals = 2;

  /// Convierte un texto del usuario en centésimas (o centavos).
  ///
  /// - Acepta el punto o la coma como separador decimal, una sola vez.
  /// - No acepta separadores de miles, signos ni más de [decimals] decimales.
  /// - Devuelve `null` si el texto no es un número válido.
  static int? parse(String text) {
    final value = text.trim();

    if (!RegExp(r'^\d+([.,]\d*)?$').hasMatch(value) &&
        !RegExp(r'^[.,]\d+$').hasMatch(value)) {
      return null;
    }

    final parts = value.split(RegExp('[.,]'));
    final whole = parts[0].isEmpty ? '0' : parts[0];
    final fraction = parts.length > 1 ? parts[1] : '';

    if (fraction.length > decimals) return null;

    // Límite de dígitos para no desbordar el entero (ver los máximos de
    // InvoiceLimits).
    if (whole.replaceFirst(RegExp('^0+'), '').length > 12) return null;

    return int.parse(whole) * 100 + int.parse(fraction.padRight(decimals, '0'));
  }

  /// Indica si el texto tiene más decimales de los admitidos.
  static bool hasTooManyDecimals(String text) {
    final match = RegExp(r'[.,](\d+)$').firstMatch(text.trim());
    return match != null && match.group(1)!.length > decimals;
  }

  /// Valor para la API (`number`).
  static num toNumber(int hundredths) {
    return hundredths % 100 == 0 ? hundredths ~/ 100 : hundredths / 100;
  }

  /// Valor de la API en centésimas, redondeado al centavo.
  static int fromNumber(num value) => (value * 100).round();

  /// Texto para editar: sin separadores de miles y sin ceros sobrantes.
  static String toInput(int hundredths) {
    final whole = hundredths ~/ 100;
    final fraction = hundredths % 100;

    if (fraction == 0) return '$whole';
    if (fraction % 10 == 0) return '$whole.${fraction ~/ 10}';
    return '$whole.${fraction.toString().padLeft(2, '0')}';
  }

  /// Monto con separador de miles y dos decimales: `RD$ 1,234.50`.
  static String money(int cents) {
    final sign = cents < 0 ? '-' : '';
    final value = cents.abs();
    final fraction = (value % 100).toString().padLeft(2, '0');

    return '${sign}RD\$ ${_thousands(value ~/ 100)}.$fraction';
  }

  /// Cantidad con separador de miles y solo los decimales necesarios.
  static String quantity(int hundredths) {
    final whole = _thousands(hundredths ~/ 100);
    final fraction = hundredths % 100;

    if (fraction == 0) return whole;
    if (fraction % 10 == 0) return '$whole.${fraction ~/ 10}';
    return '$whole.${fraction.toString().padLeft(2, '0')}';
  }

  static String _thousands(int value) {
    final digits = value.toString();
    final buffer = StringBuffer();

    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(',');
      buffer.write(digits[i]);
    }

    return buffer.toString();
  }

  /// Redondeo al entero más cercano; las mitades se alejan de cero, como la
  /// API (`0.025` → `0.03`). Solo para valores no negativos.
  static int divideRounded(int numerator, int denominator) {
    return (numerator * 2 + denominator) ~/ (denominator * 2);
  }
}
