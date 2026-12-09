/// Tasas de cambio referenciales contra el peso dominicano (`GET /tasas`,
/// EXT-001). La API las toma de open.er-api.com cada 6 horas; no son la tasa
/// oficial del Banco Central.
class ExchangeRate {
  /// Código ISO, por ejemplo `USD`.
  final String moneda;
  final String nombre;

  /// Pesos dominicanos por una unidad de [moneda].
  final double dopPorUnidad;

  const ExchangeRate({
    required this.moneda,
    required this.nombre,
    required this.dopPorUnidad,
  });
}

/// Resultado de convertir un monto entre dos monedas, calculado por la API.
class CurrencyConversion {
  final num monto;
  final String de;
  final String a;
  final num resultado;
  final num tasa;

  const CurrencyConversion({
    required this.monto,
    required this.de,
    required this.a,
    required this.resultado,
    required this.tasa,
  });
}

class ExchangeRates {
  /// Moneda base de las tasas (`DOP`).
  final String base;
  final DateTime? actualizado;
  final String? fuente;
  final List<ExchangeRate> tasas;

  /// Solo si se pidió una conversión.
  final CurrencyConversion? conversion;

  const ExchangeRates({
    required this.base,
    required this.tasas,
    this.actualizado,
    this.fuente,
    this.conversion,
  });

  /// Monedas para el conversor: la base primero y luego las de la lista.
  List<String> get monedas => [
    base,
    for (final t in tasas)
      if (t.moneda != base) t.moneda,
  ];
}

/// `GET /tasas`. Lanza `ApiException`.
abstract interface class ExchangeRatesRepository {
  /// Tasas actuales.
  Future<ExchangeRates> fetchRates();

  /// Tasas más la conversión de [montoCentesimas] (dos decimales, en
  /// centésimas) de [de] a [a].
  Future<ExchangeRates> convert({
    required int montoCentesimas,
    required String de,
    required String a,
  });
}
