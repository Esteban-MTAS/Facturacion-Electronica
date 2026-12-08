/// Tipos de e-CF que emite el formulario (FAC-001).
///
/// Los demás tipos del catálogo (33, 34, 44 y 45) no forman parte de la
/// tarea: las notas se emiten desde una factura y 44/45 son opcionales.
enum InvoiceType {
  /// Factura de Crédito Fiscal: requiere RNC y razón social del cliente.
  creditoFiscal('31', 'Crédito fiscal'),

  /// Factura de Consumo: cliente opcional (obligatorio desde RD$250,000).
  consumo('32', 'Consumo');

  final String code;
  final String shortName;

  const InvoiceType(this.code, this.shortName);

  static InvoiceType? fromCode(String code) {
    for (final type in values) {
      if (type.code == code) return type;
    }

    return null;
  }
}

/// Bien o servicio (`bien_servicio`).
enum ItemKind {
  bien(1),
  servicio(2);

  final int code;

  const ItemKind(this.code);

  static ItemKind? fromCode(int code) {
    for (final kind in values) {
      if (kind.code == code) return kind;
    }

    return null;
  }
}
