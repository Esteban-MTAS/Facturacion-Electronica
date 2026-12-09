/// Estado del e-CF en la DGII (`estado_dgii`, OpenAPI 1.5.0).
enum DgiiStatus {
  enviado('enviado', 'Enviada a la DGII'),
  aceptado('aceptado', 'Aceptada por la DGII'),
  aceptadoConObservaciones('aceptado_obs', 'Aceptada con observaciones'),
  rechazado('rechazado', 'Rechazada por la DGII'),
  desconocido('', 'Estado desconocido');

  final String code;
  final String label;

  const DgiiStatus(this.code, this.label);

  static DgiiStatus fromCode(Object? code) {
    for (final status in values) {
      if (status != desconocido && status.code == code) return status;
    }
    return desconocido;
  }

  /// La DGII ya respondió: no hace falta seguir consultando.
  bool get isFinal =>
      this == aceptado || this == aceptadoConObservaciones || this == rechazado;

  bool get isAccepted => this == aceptado || this == aceptadoConObservaciones;
}

/// Factura emitida (`Factura` de `POST /facturas`).
class IssuedInvoice {
  final String id;
  final String uid;
  final String ncf;
  final String tipoEcf;
  final String tipoNombre;

  /// Montos en centavos.
  final int subtotal;
  final int totalItbis;
  final int total;

  final DgiiStatus estado;
  final String? mensajeDgii;
  final String? fechaEmision;
  final String? razonSocialReceptor;
  final String? rncReceptor;

  const IssuedInvoice({
    required this.id,
    required this.uid,
    required this.ncf,
    required this.tipoEcf,
    required this.tipoNombre,
    required this.subtotal,
    required this.totalItbis,
    required this.total,
    required this.estado,
    this.mensajeDgii,
    this.fechaEmision,
    this.razonSocialReceptor,
    this.rncReceptor,
  });

  /// Aplica una consulta de `GET /facturas/{id}/estado`.
  IssuedInvoice withStatus(InvoiceStatusCheck check) {
    return IssuedInvoice(
      id: id,
      uid: uid,
      ncf: check.ncf.isEmpty ? ncf : check.ncf,
      tipoEcf: tipoEcf,
      tipoNombre: tipoNombre,
      subtotal: subtotal,
      totalItbis: totalItbis,
      total: total,
      estado: check.estado,
      mensajeDgii: check.mensajeDgii ?? mensajeDgii,
      fechaEmision: fechaEmision,
      razonSocialReceptor: razonSocialReceptor,
      rncReceptor: rncReceptor,
    );
  }

  @override
  bool operator ==(Object other) => other is IssuedInvoice && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

/// Respuesta de `GET /facturas/{id}/estado`.
class InvoiceStatusCheck {
  final String ncf;
  final DgiiStatus estado;
  final String nombreEstado;
  final bool esFinal;
  final String? mensajeDgii;
  final String? sugerencia;

  const InvoiceStatusCheck({
    required this.ncf,
    required this.estado,
    required this.nombreEstado,
    required this.esFinal,
    this.mensajeDgii,
    this.sugerencia,
  });
}
