import '../../domain/decimal_amount.dart';
import '../../domain/entities/invoice_totals.dart';

/// Lectura de `Calculo` (`POST /facturas/calcular` → `{ok, calculo}`).
///
/// Los montos son obligatorios: si falta alguno, la respuesta no sirve para
/// comparar y se lanza [FormatException].
abstract final class InvoiceCalculationModel {
  static InvoiceCalculation fromResponse(dynamic data) {
    if (data is! Map || data['calculo'] is! Map) {
      throw const FormatException('Falta «calculo».');
    }

    final calculo = data['calculo'] as Map;
    final items = calculo['items'];

    if (items is! List) throw const FormatException('Faltan los items.');

    final lines = [
      for (final item in items)
        if (item is Map)
          LineTotals(
            subtotal: _cents(item, 'subtotal'),
            itbis: _cents(item, 'itbis'),
          )
        else
          throw const FormatException('Item no válido.'),
    ];

    final avisos = calculo['avisos'];
    final valida = calculo['valida_para_emitir'];

    if (valida is! bool) {
      throw const FormatException('Falta «valida_para_emitir».');
    }

    return InvoiceCalculation(
      totals: InvoiceTotals(
        lines: List.unmodifiable(lines),
        descuentos: _cents(calculo, 'descuentos'),
        gravado18: _cents(calculo, 'gravado_18'),
        gravado16: _cents(calculo, 'gravado_16'),
        exento: _cents(calculo, 'exento'),
        subtotal: _cents(calculo, 'subtotal'),
        itbis18: _cents(calculo, 'itbis_18'),
        itbis16: _cents(calculo, 'itbis_16'),
        totalItbis: _cents(calculo, 'total_itbis'),
        total: _cents(calculo, 'total'),
      ),
      envioDgii: calculo['envio_dgii']?.toString() ?? '',
      validaParaEmitir: valida,
      avisos: avisos is List
          ? List.unmodifiable(avisos.map((aviso) => aviso.toString()))
          : const [],
    );
  }

  static int _cents(Map map, String key) {
    final value = map[key];

    if (value is num && value.isFinite) return DecimalAmount.fromNumber(value);

    throw FormatException('Falta «$key».');
  }
}
