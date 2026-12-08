import '../decimal_amount.dart';
import '../entities/invoice_line.dart';
import '../entities/invoice_totals.dart';

/// Cálculo local de los totales, con las mismas reglas que
/// `POST /facturas/calcular` (comprobadas con la API el 7 de diciembre de
/// 2026, ver docs/INVOICE_FORM.md):
///
/// - Subtotal de la línea: cantidad × precio − descuento, redondeado al
///   centavo (las mitades hacia arriba).
/// - ITBIS de la línea: subtotal ya redondeado × tasa, redondeado al centavo.
/// - Totales: suma de las líneas; total = subtotal + ITBIS.
///
/// Se calcula con enteros (centavos), así que el resultado es exacto.
abstract final class InvoiceCalculator {
  static LineTotals line(InvoiceLine line) {
    final net = line.grossTenThousandths - line.discount * 100;
    final subtotal = DecimalAmount.divideRounded(net < 0 ? 0 : net, 100);
    final itbis = DecimalAmount.divideRounded(subtotal * line.itbisRate, 100);

    return LineTotals(subtotal: subtotal, itbis: itbis);
  }

  static InvoiceTotals totals(List<InvoiceLine> lines) {
    var descuentos = 0;
    var gravado18 = 0;
    var gravado16 = 0;
    var exento = 0;
    var itbis18 = 0;
    var itbis16 = 0;

    final lineTotals = <LineTotals>[];

    for (final item in lines) {
      final result = line(item);
      lineTotals.add(result);
      descuentos += item.discount;

      switch (item.itbisRate) {
        case 18:
          gravado18 += result.subtotal;
          itbis18 += result.itbis;
        case 16:
          gravado16 += result.subtotal;
          itbis16 += result.itbis;
        default:
          exento += result.subtotal;
      }
    }

    final subtotal = gravado18 + gravado16 + exento;
    final totalItbis = itbis18 + itbis16;

    return InvoiceTotals(
      lines: List.unmodifiable(lineTotals),
      descuentos: descuentos,
      gravado18: gravado18,
      gravado16: gravado16,
      exento: exento,
      subtotal: subtotal,
      itbis18: itbis18,
      itbis16: itbis16,
      totalItbis: totalItbis,
      total: subtotal + totalItbis,
    );
  }
}
