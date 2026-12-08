import '../../../invoices/domain/entities/invoice_type.dart';

/// Producto o servicio del catálogo del usuario (`Producto`, OpenAPI 1.5.0).
class Product {
  final String id;
  final String nombre;
  final String? codigo;
  final String? descripcion;
  final String? categoria;

  /// Precio unitario sin ITBIS, en centavos.
  final int precio;

  /// 18, 16 o 0.
  final int tasaItbis;
  final ItemKind kind;
  final bool activo;
  final String? imagenUrl;

  const Product({
    required this.id,
    required this.nombre,
    required this.precio,
    this.codigo,
    this.descripcion,
    this.categoria,
    this.tasaItbis = 18,
    this.kind = ItemKind.bien,
    this.activo = true,
    this.imagenUrl,
  });

  /// Precio con ITBIS, en centavos (redondeado al centavo).
  int get precioConItbis => precio + (precio * tasaItbis / 100).round();

  bool get esServicio => kind == ItemKind.servicio;
}

/// Datos que el usuario escribe al crear o editar un producto
/// (`ProductoNuevo`).
class ProductInput {
  final String nombre;

  /// Centavos, sin ITBIS.
  final int precio;
  final String codigo;
  final String descripcion;
  final String categoria;
  final int tasaItbis;
  final ItemKind kind;
  final bool activo;

  const ProductInput({
    required this.nombre,
    required this.precio,
    this.codigo = '',
    this.descripcion = '',
    this.categoria = '',
    this.tasaItbis = 18,
    this.kind = ItemKind.bien,
    this.activo = true,
  });
}
