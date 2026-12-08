/// Cuerpo de `POST /clientes` y `PUT /clientes/{id}` (`ClienteNuevo`).
///
/// Solo `nombre` es obligatorio en el contrato. El RNC (`rnc`, 9 u 11
/// dígitos) es opcional; los campos vacíos no se envían.
class ClienteRequest {
  final String nombre;
  final String rncCedula;
  final String? correo;
  final String? telefono;
  final String? direccion;

  const ClienteRequest({
    required this.nombre,
    required this.rncCedula,
    this.correo,
    this.telefono,
    this.direccion,
  });

  Map<String, dynamic> toJson() {
    return {
      'nombre': nombre.trim(),
      ..._si('rnc', rncCedula),
      ..._si('correo', correo),
      ..._si('telefono', telefono),
      ..._si('direccion', direccion),
    };
  }

  static Map<String, dynamic> _si(String key, String? value) {
    final text = value?.trim();
    return (text == null || text.isEmpty) ? const {} : {key: text};
  }
}
