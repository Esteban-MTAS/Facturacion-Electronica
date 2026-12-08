import '../../domain/entities/cliente.dart';

class ClienteModel extends Cliente {
  const ClienteModel({
    required super.id,
    required super.nombre,
    required super.rncCedula,
    super.correo,
    super.telefono,
    super.direccion,
  });

  /// Construye el modelo desde el objeto `Cliente` del contrato OpenAPI
  /// (`id`, `rnc`, `nombre`, `telefono`, `correo`, `direccion`...).
  ///
  /// Lanza [FormatException] si falta `id` o `nombre`; el datasource la
  /// convierte en `INVALID_RESPONSE`.
  factory ClienteModel.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final nombre = json['nombre'];
    if (id == null || nombre is! String) {
      throw const FormatException('Cliente sin id o nombre.');
    }

    return ClienteModel(
      id: id.toString(),
      nombre: nombre,
      rncCedula: (json['rnc'] ?? '').toString(),
      correo: _opcional(json['correo']),
      telefono: _opcional(json['telefono']),
      direccion: _opcional(json['direccion']),
    );
  }

  static String? _opcional(Object? value) {
    if (value == null) return null;
    final text = value.toString().trim();
    return text.isEmpty ? null : text;
  }
}
