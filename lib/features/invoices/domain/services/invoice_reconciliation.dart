import '../entities/invoice_totals.dart';

/// Diferencia entre el cálculo del teléfono y el de la API, en centavos.
class TotalsDifference {
  final String label;
  final int local;
  final int api;

  /// Los valores son cantidades (líneas), no montos.
  final bool isCount;

  const TotalsDifference(
    this.label,
    this.local,
    this.api, {
    this.isCount = false,
  });

  @override
  bool operator ==(Object other) =>
      other is TotalsDifference &&
      other.label == label &&
      other.local == local &&
      other.api == api;

  @override
  int get hashCode => Object.hash(label, local, api);

  @override
  String toString() => '$label: $local ≠ $api';
}

/// Compara los totales del teléfono con los de `POST /facturas/calcular`.
///
/// Una lista vacía significa que coinciden al centavo. Si no coinciden, la
/// API manda: es la que genera el e-CF.
abstract final class InvoiceReconciliation {
  static List<TotalsDifference> compare(
    InvoiceTotals local,
    InvoiceTotals api,
  ) {
    final differences = <TotalsDifference>[];

    void check(String label, int a, int b) {
      if (a != b) differences.add(TotalsDifference(label, a, b));
    }

    if (local.lines.length != api.lines.length) {
      differences.add(
        TotalsDifference(
          'Cantidad de líneas',
          local.lines.length,
          api.lines.length,
          isCount: true,
        ),
      );
    } else {
      for (var i = 0; i < local.lines.length; i++) {
        check(
          'Línea ${i + 1}: subtotal',
          local.lines[i].subtotal,
          api.lines[i].subtotal,
        );
        check(
          'Línea ${i + 1}: ITBIS',
          local.lines[i].itbis,
          api.lines[i].itbis,
        );
      }
    }

    check('Descuentos', local.descuentos, api.descuentos);
    check('Gravado 18 %', local.gravado18, api.gravado18);
    check('Gravado 16 %', local.gravado16, api.gravado16);
    check('Exento', local.exento, api.exento);
    check('Subtotal', local.subtotal, api.subtotal);
    check('ITBIS 18 %', local.itbis18, api.itbis18);
    check('ITBIS 16 %', local.itbis16, api.itbis16);
    check('Total ITBIS', local.totalItbis, api.totalItbis);
    check('Total', local.total, api.total);

    return differences;
  }
}
