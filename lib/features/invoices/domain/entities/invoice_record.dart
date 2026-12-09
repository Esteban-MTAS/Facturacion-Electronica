import 'issued_invoice.dart';

/// Línea de una factura emitida (`Factura.items`).
class InvoiceRecordItem {
  final int linea;
  final String descripcion;

  /// Centésimas.
  final int cantidad;

  /// Centavos.
  final int precioUnitario;
  final int descuento;
  final int tasaItbis;
  final int itbis;
  final int subtotal;

  const InvoiceRecordItem({
    required this.linea,
    required this.descripcion,
    required this.cantidad,
    required this.precioUnitario,
    this.descuento = 0,
    this.tasaItbis = 18,
    this.itbis = 0,
    this.subtotal = 0,
  });
}

/// Foto o firma adjunta a una factura (`Adjunto`).
class InvoiceAttachment {
  final String id;
  final String categoria;
  final String? descripcion;
  final String url;
  final DateTime? creado;

  const InvoiceAttachment({
    required this.id,
    required this.categoria,
    required this.url,
    this.descripcion,
    this.creado,
  });

  String get categoriaLabel => switch (categoria) {
    'recibo' => 'Recibo',
    'firma' => 'Firma',
    'foto' => 'Foto',
    _ => 'Otro',
  };
}

/// Factura de «Mis facturas» (`Factura` de `GET /facturas` y
/// `GET /facturas/{id}`).
class InvoiceRecord {
  final String id;
  final String ncf;
  final String tipoEcf;
  final String tipoNombre;
  final String? fechaEmision;
  final DateTime? creado;
  final String? rncReceptor;
  final String? razonSocialReceptor;
  final String? direccionReceptor;

  /// Centavos.
  final int subtotal;
  final int totalItbis;
  final int total;

  final DgiiStatus estado;
  final String? mensajeDgii;
  final double? latitud;
  final double? longitud;
  final String? qrUrl;
  final bool anulada;
  final List<InvoiceRecordItem> items;
  final List<InvoiceAttachment> adjuntos;

  const InvoiceRecord({
    required this.id,
    required this.ncf,
    required this.tipoEcf,
    required this.total,
    required this.estado,
    this.tipoNombre = '',
    this.fechaEmision,
    this.creado,
    this.rncReceptor,
    this.razonSocialReceptor,
    this.direccionReceptor,
    this.subtotal = 0,
    this.totalItbis = 0,
    this.mensajeDgii,
    this.latitud,
    this.longitud,
    this.qrUrl,
    this.anulada = false,
    this.items = const [],
    this.adjuntos = const [],
  });

  bool get hasLocation => latitud != null && longitud != null;

  /// Nombre del cliente para las listas.
  String get clienteLabel =>
      razonSocialReceptor ??
      (rncReceptor != null ? 'RNC $rncReceptor' : 'Consumidor final');

  /// Datos para abrir el resultado de la emisión y su consulta de estado.
  IssuedInvoice toIssued() => IssuedInvoice(
    id: id,
    uid: '',
    ncf: ncf,
    tipoEcf: tipoEcf,
    tipoNombre: tipoNombre,
    subtotal: subtotal,
    totalItbis: totalItbis,
    total: total,
    estado: estado,
    mensajeDgii: mensajeDgii,
    fechaEmision: fechaEmision,
    razonSocialReceptor: razonSocialReceptor,
    rncReceptor: rncReceptor,
  );

  InvoiceRecord copyWith({
    DgiiStatus? estado,
    String? mensajeDgii,
    List<InvoiceAttachment>? adjuntos,
  }) {
    return InvoiceRecord(
      id: id,
      ncf: ncf,
      tipoEcf: tipoEcf,
      tipoNombre: tipoNombre,
      fechaEmision: fechaEmision,
      creado: creado,
      rncReceptor: rncReceptor,
      razonSocialReceptor: razonSocialReceptor,
      direccionReceptor: direccionReceptor,
      subtotal: subtotal,
      totalItbis: totalItbis,
      total: total,
      estado: estado ?? this.estado,
      mensajeDgii: mensajeDgii ?? this.mensajeDgii,
      latitud: latitud,
      longitud: longitud,
      qrUrl: qrUrl,
      anulada: anulada,
      items: items,
      adjuntos: adjuntos ?? this.adjuntos,
    );
  }
}

/// Una página de `GET /facturas`.
class InvoicePage {
  final List<InvoiceRecord> facturas;
  final int total;
  final int pagina;

  const InvoicePage({
    required this.facturas,
    required this.total,
    required this.pagina,
  });
}

/// Enlace público temporal del PDF (`POST /facturas/{id}/compartir`).
class InvoiceShareLink {
  final String url;
  final String? whatsappUrl;
  final String? mailtoUrl;
  final DateTime? expira;

  const InvoiceShareLink({
    required this.url,
    this.whatsappUrl,
    this.mailtoUrl,
    this.expira,
  });
}
