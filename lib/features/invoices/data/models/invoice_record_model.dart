import '../../../../core/utils/json_read.dart';
import '../../domain/entities/invoice_record.dart';
import '../../domain/entities/issued_invoice.dart';

abstract final class InvoiceRecordModel {
  /// Objeto `Factura`. Lanza [FormatException] sin `id` o `ncf`.
  static InvoiceRecord fromJson(Map<String, dynamic> json) {
    final receptor = json['receptor'];
    final ubicacion = json['ubicacion'];

    return InvoiceRecord(
      id: JsonRead.requiredText(json, 'id'),
      ncf: JsonRead.requiredText(json, 'ncf'),
      tipoEcf: JsonRead.text(json['tipo_ecf']) ?? '',
      tipoNombre: JsonRead.text(json['tipo_nombre']) ?? '',
      fechaEmision: JsonRead.text(json['fecha_emision']),
      creado: JsonRead.date(json['creado']),
      rncReceptor: receptor is Map ? JsonRead.text(receptor['rnc']) : null,
      razonSocialReceptor: receptor is Map
          ? JsonRead.text(receptor['razon_social'])
          : null,
      direccionReceptor: receptor is Map
          ? JsonRead.text(receptor['direccion'])
          : null,
      subtotal: JsonRead.cents(json['subtotal']),
      totalItbis: JsonRead.cents(json['total_itbis']),
      total: JsonRead.cents(json['total']),
      estado: DgiiStatus.fromCode(json['estado_dgii']),
      mensajeDgii: JsonRead.text(json['mensaje_dgii']),
      latitud: ubicacion is Map ? JsonRead.decimal(ubicacion['latitud']) : null,
      longitud: ubicacion is Map
          ? JsonRead.decimal(ubicacion['longitud'])
          : null,
      qrUrl: JsonRead.text(json['qr_url']),
      anulada: JsonRead.boolean(json['anulada']),
      items: [
        for (final (i, item) in JsonRead.objects(json['items']).indexed)
          InvoiceRecordItem(
            linea: JsonRead.integer(item['linea'], fallback: i + 1),
            descripcion: JsonRead.text(item['descripcion']) ?? '',
            cantidad: JsonRead.hundredths(item['cantidad']),
            precioUnitario: JsonRead.cents(item['precio_unitario']),
            descuento: JsonRead.cents(item['descuento']),
            tasaItbis: JsonRead.integer(item['tasa_itbis'], fallback: 18),
            itbis: JsonRead.cents(item['itbis']),
            subtotal: JsonRead.cents(item['subtotal']),
          ),
      ],
      adjuntos: [
        for (final adjunto in JsonRead.objects(json['adjuntos']))
          ?attachmentFromJson(adjunto),
      ],
    );
  }

  /// `Adjunto`; `null` si le falta el `id` o la `url`.
  static InvoiceAttachment? attachmentFromJson(Map<String, dynamic> json) {
    final id = JsonRead.text(json['id']);
    final url = JsonRead.text(json['url']);
    if (id == null || url == null) return null;
    return InvoiceAttachment(
      id: id,
      url: url,
      categoria: JsonRead.text(json['categoria']) ?? 'otro',
      descripcion: JsonRead.text(json['descripcion']),
      creado: JsonRead.date(json['creado']),
    );
  }
}
