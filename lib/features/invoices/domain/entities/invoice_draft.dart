import 'invoice_line.dart';
import 'invoice_type.dart';

/// Datos de la factura antes de emitirla (campos de `FacturaNueva` sin la
/// ubicación, que se añade al emitir).
class InvoiceDraft {
  final InvoiceType type;

  /// RNC (9 dígitos) o cédula (11) tal como lo escribió el usuario.
  final String rnc;
  final String razonSocial;
  final String direccion;

  final List<InvoiceLine> lines;

  /// `tipo_pago`: 1 contado, 2 crédito.
  final int tipoPago;

  /// `forma_pago`: 1 efectivo… 8 otra (catálogo `formas_pago`).
  final int formaPago;
  final String notas;

  const InvoiceDraft({
    this.type = InvoiceType.consumo,
    this.rnc = '',
    this.razonSocial = '',
    this.direccion = '',
    this.lines = const [],
    this.tipoPago = 1,
    this.formaPago = 1,
    this.notas = '',
  });

  /// RNC sin espacios ni guiones.
  String get normalizedRnc => rnc.replaceAll(RegExp(r'[\s-]'), '');

  /// El RNC tiene un formato válido: 9 u 11 dígitos.
  bool get hasValidRnc => RegExp(r'^(\d{9}|\d{11})$').hasMatch(normalizedRnc);

  InvoiceDraft copyWith({
    InvoiceType? type,
    String? rnc,
    String? razonSocial,
    String? direccion,
    List<InvoiceLine>? lines,
    int? tipoPago,
    int? formaPago,
    String? notas,
  }) {
    return InvoiceDraft(
      type: type ?? this.type,
      rnc: rnc ?? this.rnc,
      razonSocial: razonSocial ?? this.razonSocial,
      direccion: direccion ?? this.direccion,
      lines: lines ?? this.lines,
      tipoPago: tipoPago ?? this.tipoPago,
      formaPago: formaPago ?? this.formaPago,
      notas: notas ?? this.notas,
    );
  }
}
