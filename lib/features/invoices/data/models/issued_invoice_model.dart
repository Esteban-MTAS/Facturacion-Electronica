import '../../domain/decimal_amount.dart';
import '../../domain/entities/issued_invoice.dart';

/// Lectura de las respuestas de emisión y de estado (OpenAPI 1.5.0).
///
/// Lanza [FormatException] si faltan los datos imprescindibles; el datasource
/// la convierte en `INVALID_RESPONSE`.
abstract final class IssuedInvoiceModel {
  /// `POST /facturas` → `{ok, factura}`.
  static IssuedInvoice fromResponse(dynamic data) {
    if (data is! Map || data['ok'] != true || data['factura'] is! Map) {
      throw const FormatException('Falta «factura».');
    }

    final factura = data['factura'] as Map;
    final id = factura['id'];
    final ncf = factura['ncf'];
    if (id == null || id.toString().isEmpty) {
      throw const FormatException('Factura sin id.');
    }
    if (ncf is! String || ncf.isEmpty) {
      throw const FormatException('Factura sin NCF.');
    }

    final receptor = factura['receptor'];

    return IssuedInvoice(
      id: id.toString(),
      uid: factura['uid']?.toString() ?? '',
      ncf: ncf,
      tipoEcf: factura['tipo_ecf']?.toString() ?? '',
      tipoNombre: factura['tipo_nombre']?.toString() ?? '',
      subtotal: _cents(factura, 'subtotal'),
      totalItbis: _cents(factura, 'total_itbis'),
      total: _cents(factura, 'total'),
      estado: DgiiStatus.fromCode(factura['estado_dgii']),
      mensajeDgii: _text(factura['mensaje_dgii']),
      fechaEmision: _text(factura['fecha_emision']),
      razonSocialReceptor: receptor is Map
          ? _text(receptor['razon_social'])
          : null,
      rncReceptor: receptor is Map ? _text(receptor['rnc']) : null,
    );
  }

  /// `GET /facturas/{id}/estado`.
  static InvoiceStatusCheck statusFromResponse(dynamic data) {
    if (data is! Map || data['ok'] != true) {
      throw const FormatException('Respuesta de estado no válida.');
    }

    final esFinal = data['es_final'];
    if (esFinal is! bool) throw const FormatException('Falta «es_final».');

    final estado = DgiiStatus.fromCode(data['estado_dgii']);
    if (estado == DgiiStatus.desconocido) {
      throw const FormatException('Estado DGII desconocido.');
    }

    return InvoiceStatusCheck(
      ncf: data['ncf']?.toString() ?? '',
      estado: estado,
      nombreEstado: _text(data['nombre_estado']) ?? estado.label,
      esFinal: esFinal,
      mensajeDgii: _text(data['mensaje_dgii']),
      sugerencia: _text(data['sugerencia']),
    );
  }

  static int _cents(Map map, String key) {
    final value = map[key];
    if (value is num && value.isFinite) return DecimalAmount.fromNumber(value);
    throw FormatException('Falta «$key».');
  }

  static String? _text(Object? value) {
    final text = value?.toString().trim();
    return (text == null || text.isEmpty) ? null : text;
  }
}
