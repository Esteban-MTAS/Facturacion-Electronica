import 'invoice_type.dart';

/// Límites del formulario.
///
/// - Longitudes: las del e-CF de la DGII (`NombreItem` 80,
///   `RazonSocialComprador` 150, `DireccionComprador` 100). La descripción
///   coincide con el nombre de `ProductoNuevo` (máx. 80) del contrato.
/// - Máximos numéricos: decisión del proyecto para que el cálculo exacto en
///   enteros no se desborde.
abstract final class InvoiceLimits {
  static const descriptionLength = 80;
  static const businessNameLength = 150;
  static const addressLength = 100;
  static const notesLength = 250;

  /// 99,999.99 unidades.
  static const maxQuantity = 9999999;

  /// RD$ 9,999,999.99 por unidad.
  static const maxUnitPrice = 999999999;

  /// Tasas de ITBIS del contrato (`Item.tasa_itbis`).
  static const itbisRates = [18, 16, 0];

  /// Una factura 32 desde este total exige el RNC del cliente (en centavos).
  static const consumerReceiverThreshold = 25000000;
}

/// Producto o servicio de la factura: escrito a mano o elegido del catálogo
/// de productos (PRO-001).
class InvoiceLine {
  /// Identificador local, solo para editar la línea en el formulario.
  final int id;
  final String descripcion;
  final ItemKind kind;

  /// Cantidad en centésimas: 250 = 2.5 unidades.
  final int quantity;

  /// Precio unitario sin ITBIS, en centavos.
  final int unitPrice;

  /// 18, 16 o 0.
  final int itbisRate;

  /// Descuento de la línea (monto total, no porcentaje), en centavos.
  final int discount;

  /// `producto_id` si la línea sale del catálogo y conserva sus datos
  /// (nombre, tipo, precio e ITBIS). Se pierde al cambiar alguno de ellos.
  final String? productoId;

  const InvoiceLine({
    required this.id,
    required this.descripcion,
    required this.quantity,
    required this.unitPrice,
    this.kind = ItemKind.bien,
    this.itbisRate = 18,
    this.discount = 0,
    this.productoId,
  });

  InvoiceLine copyWith({int? id}) {
    return InvoiceLine(
      id: id ?? this.id,
      descripcion: descripcion,
      kind: kind,
      quantity: quantity,
      unitPrice: unitPrice,
      itbisRate: itbisRate,
      discount: discount,
      productoId: productoId,
    );
  }

  /// Los datos que vienen del producto (nombre, tipo, precio e ITBIS) son
  /// iguales en las dos líneas.
  bool sameProductData(InvoiceLine other) =>
      other.descripcion.trim() == descripcion.trim() &&
      other.kind == kind &&
      other.unitPrice == unitPrice &&
      other.itbisRate == itbisRate;

  /// Cantidad por precio, en diezmilésimas (centésimas por centavos).
  int get grossTenThousandths => quantity * unitPrice;

  @override
  bool operator ==(Object other) {
    return other is InvoiceLine &&
        other.id == id &&
        other.descripcion == descripcion &&
        other.kind == kind &&
        other.quantity == quantity &&
        other.unitPrice == unitPrice &&
        other.itbisRate == itbisRate &&
        other.discount == discount &&
        other.productoId == productoId;
  }

  @override
  int get hashCode => Object.hash(
    id,
    descripcion,
    kind,
    quantity,
    unitPrice,
    itbisRate,
    discount,
    productoId,
  );
}
