import 'invoice_type.dart';

/// Opción de un catálogo numérico (`{codigo, nombre}`).
class CatalogOption {
  final int code;
  final String name;

  const CatalogOption(this.code, this.name);

  @override
  bool operator ==(Object other) =>
      other is CatalogOption && other.code == code && other.name == name;

  @override
  int get hashCode => Object.hash(code, name);
}

/// Tipo de e-CF con su nombre y uso según el catálogo.
class InvoiceTypeInfo {
  final InvoiceType type;
  final String name;
  final String usage;

  const InvoiceTypeInfo(this.type, this.name, this.usage);
}

/// Listas del formulario, tomadas de `GET /catalogos` como pide el mandato.
///
/// Solo se conservan las opciones que el formulario sabe manejar: los tipos
/// 31 y 32, y las tasas de ITBIS del contrato (18, 16 y 0).
class InvoiceCatalogs {
  final List<InvoiceTypeInfo> types;
  final List<CatalogOption> tiposPago;
  final List<CatalogOption> formasPago;
  final List<CatalogOption> tasasItbis;
  final List<CatalogOption> bienServicio;

  const InvoiceCatalogs({
    required this.types,
    required this.tiposPago,
    required this.formasPago,
    required this.tasasItbis,
    required this.bienServicio,
  });

  InvoiceTypeInfo? typeInfo(InvoiceType type) {
    for (final info in types) {
      if (info.type == type) return info;
    }

    return null;
  }
}
