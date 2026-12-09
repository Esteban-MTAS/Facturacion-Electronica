import '../../../../core/utils/json_read.dart';
import '../../../invoices/domain/decimal_amount.dart';
import '../../../invoices/domain/entities/invoice_type.dart';
import '../../domain/entities/product.dart';

abstract final class ProductModel {
  /// Objeto `Producto` del contrato. Lanza [FormatException] sin `id`,
  /// `nombre` o `precio`.
  static Product fromJson(Map<String, dynamic> json) {
    final id = JsonRead.requiredText(json, 'id');
    final nombre = JsonRead.requiredText(json, 'nombre');
    if (json['precio'] is! num && json['precio'] is! String) {
      throw const FormatException('Falta «precio».');
    }

    final bienServicio = JsonRead.integer(json['bien_servicio'], fallback: 0);
    final tipo = JsonRead.text(json['tipo']);
    final kind =
        ItemKind.fromCode(bienServicio) ??
        (tipo == 'servicio' ? ItemKind.servicio : ItemKind.bien);

    return Product(
      id: id,
      nombre: nombre,
      precio: JsonRead.cents(json['precio']),
      codigo: JsonRead.text(json['codigo']),
      descripcion: JsonRead.text(json['descripcion']),
      categoria: JsonRead.text(json['categoria']),
      tasaItbis: JsonRead.integer(json['tasa_itbis'], fallback: 18),
      kind: kind,
      activo: JsonRead.boolean(json['activo'], fallback: true),
      imagenUrl: JsonRead.text(json['imagen_url']),
    );
  }

  /// Cuerpo de `POST /productos` y `PUT /productos/{id}` (`ProductoNuevo`).
  ///
  /// En la edición los campos opcionales vacíos se envían como `""` para
  /// borrarlos; al crear se omiten.
  static Map<String, dynamic> toJson(
    ProductInput input, {
    bool forUpdate = false,
  }) {
    Map<String, dynamic> optional(String key, String value) {
      final text = value.trim();
      if (text.isEmpty && !forUpdate) return const {};
      return {key: text};
    }

    return {
      'nombre': input.nombre.trim(),
      'precio': DecimalAmount.toNumber(input.precio),
      'tasa_itbis': input.tasaItbis,
      'bien_servicio': input.kind.code,
      'activo': input.activo,
      ...optional('codigo', input.codigo),
      ...optional('descripcion', input.descripcion),
      ...optional('categoria', input.categoria),
    };
  }
}
