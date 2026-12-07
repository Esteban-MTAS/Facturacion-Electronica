import '../../domain/decimal_amount.dart';
import '../../domain/entities/invoice_draft.dart';
import '../../domain/entities/invoice_line.dart';

/// Cuerpos de las solicitudes de facturas (OpenAPI 1.5.0).
abstract final class InvoiceRequest {
  /// `POST /facturas/calcular`: tipo, RNC (si tiene formato válido) e items.
  ///
  /// El RNC incompleto se omite para no provocar un 422 mientras el usuario
  /// escribe; la validación local ya lo señala.
  static Map<String, dynamic> calculation(InvoiceDraft draft) {
    return {
      'tipo_ecf': draft.type.code,
      if (draft.hasValidRnc) 'rnc_receptor': draft.normalizedRnc,
      'items': [for (final line in draft.lines) item(line)],
    };
  }

  /// Campos de `FacturaNueva` sin `latitud` ni `longitud`: la emisión
  /// (FAC-003) los añade con `GeoLocation.toRequestFields()`.
  static Map<String, dynamic> issue(InvoiceDraft draft) {
    final razonSocial = draft.razonSocial.trim();
    final direccion = draft.direccion.trim();
    final notas = draft.notas.trim();

    return {
      'tipo_ecf': draft.type.code,
      if (draft.normalizedRnc.isNotEmpty) 'rnc_receptor': draft.normalizedRnc,
      if (razonSocial.isNotEmpty) 'razon_social_receptor': razonSocial,
      if (direccion.isNotEmpty) 'direccion_receptor': direccion,
      'items': [for (final line in draft.lines) item(line)],
      'tipo_pago': draft.tipoPago,
      'forma_pago': draft.formaPago,
      if (notas.isNotEmpty) 'notas': notas,
    };
  }

  /// `Item` escrito a mano (`descripcion` + `precio_unitario`).
  static Map<String, dynamic> item(InvoiceLine line) {
    return {
      'descripcion': line.descripcion.trim(),
      'cantidad': DecimalAmount.toNumber(line.quantity),
      'precio_unitario': DecimalAmount.toNumber(line.unitPrice),
      'tasa_itbis': line.itbisRate,
      'bien_servicio': line.kind.code,
      if (line.discount > 0) 'descuento': DecimalAmount.toNumber(line.discount),
    };
  }
}
