/// Montos de una línea, en centavos.
class LineTotals {
  /// Cantidad por precio menos el descuento, redondeado al centavo.
  final int subtotal;
  final int itbis;

  const LineTotals({required this.subtotal, required this.itbis});

  @override
  bool operator ==(Object other) =>
      other is LineTotals && other.subtotal == subtotal && other.itbis == itbis;

  @override
  int get hashCode => Object.hash(subtotal, itbis);
}

/// Totales de la factura, en centavos. Mismos campos que `Calculo` de
/// `POST /facturas/calcular`.
class InvoiceTotals {
  final List<LineTotals> lines;
  final int descuentos;
  final int gravado18;
  final int gravado16;
  final int exento;
  final int subtotal;
  final int itbis18;
  final int itbis16;
  final int totalItbis;
  final int total;

  const InvoiceTotals({
    this.lines = const [],
    this.descuentos = 0,
    this.gravado18 = 0,
    this.gravado16 = 0,
    this.exento = 0,
    this.subtotal = 0,
    this.itbis18 = 0,
    this.itbis16 = 0,
    this.totalItbis = 0,
    this.total = 0,
  });

  static const empty = InvoiceTotals();
}

/// Resultado de `POST /facturas/calcular`.
class InvoiceCalculation {
  final InvoiceTotals totals;

  /// `envio_dgii`: «RFCE (resumen factura consumo)» o «e-CF completo».
  final String envioDgii;
  final bool validaParaEmitir;
  final List<String> avisos;

  const InvoiceCalculation({
    required this.totals,
    required this.envioDgii,
    required this.validaParaEmitir,
    this.avisos = const [],
  });
}
