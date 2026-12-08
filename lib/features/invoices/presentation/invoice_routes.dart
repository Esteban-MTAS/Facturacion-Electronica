abstract final class InvoiceRoutes {
  /// Formulario de una factura nueva (FAC-001).
  static const newInvoice = '/facturas/nueva';

  /// Resultado de la emisión y estado DGII (FAC-003). Recibe la factura
  /// emitida en `extra`.
  static const issued = '/facturas/emitida';

  /// Mapa con un marcador por factura (HIS-003).
  static const map = '/facturas/mapa';

  /// Verificar una factura por su NCF o el texto de su QR.
  static const verify = '/facturas/verificar';

  /// Parámetro de ruta con el `id` de la factura.
  static const idParam = 'facturaId';

  /// Detalle de una factura (HIS-002).
  static const detailPattern = '/facturas/detalle/:$idParam';

  /// PDF de la factura dentro de la app.
  static const pdfPattern = '/facturas/detalle/:$idParam/pdf';

  static String detail(String id) =>
      '/facturas/detalle/${Uri.encodeComponent(id)}';

  static String pdf(String id) => '${detail(id)}/pdf';
}
